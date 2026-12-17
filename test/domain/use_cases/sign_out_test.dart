// Feature: Sign the user out
import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:core/core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    const ended = AuthSessionEndedEvent(AuthSessionEndReason.signedOut);

    group('Given a signed-in session', () {
      late AuthRenewalHarness harness;

      setUp(() async {
        harness = AuthRenewalHarness(variant)..restoreAda();
        await pumpEventQueue();
        harness.events.clear();
        harness.states.clear();
        harness.logs.clear();
        harness.store.calls.clear();
      });

      test('When the user signs out, '
          'Then the session ends on the device before its tokens are '
          'revoked', () async {
        // Given
        final epochBefore = harness.keeper.epoch;
        final atRevocation = <String>[];
        harness.source.onRevoke = () => atRevocation.add(
          'epoch ${harness.keeper.epoch}, '
          'stored ${harness.store.values.length}, '
          '${harness.keeper.sessionState.value}',
        );
        // When
        await harness.signOut();
        await pumpEventQueue();
        // Then
        expect(atRevocation, [
          'epoch ${epochBefore + 1}, stored 0, Unauthenticated()',
        ]);
        expect(harness.events, [ended]);
        expect(harness.store.calls, ['delete auth.session']);
        expect(harness.source.revokeCalls, [
          (
            accessToken: AuthTestSessions.adaAccessToken,
            refreshToken: AuthTestSessions.adaRefreshToken,
          ),
        ]);
        expect(harness.analyticsEvents.single.name, 'auth_session_ended');
        expect(harness.analyticsEvents.single.properties, {
          'reason': 'signed_out',
        });
      });

      test("When the revocation doesn't succeed, "
          'Then the user stays signed out, and a warning names only the '
          'exception type', () async {
        // Given
        harness.source.answerRevoke(
          const Err(AuthException(type: AuthExceptionType.unreachable)),
        );
        // When
        await harness.signOut();
        await pumpEventQueue();
        // Then
        expect(harness.keeper.sessionState.value, const Unauthenticated());
        final warning = harness.logs.singleWhere(
          (entry) => entry.message == 'Revocation failed',
        );
        expect(warning.context, {'cause': 'unreachable'});
        final output = [
          ...harness.logs,
          ...harness.logs.map((entry) => entry.context),
          ...harness.analyticsEvents.map((event) => event.properties),
          ...harness.events,
        ].join('\n');
        expect(output, isNot(contains(AuthTestSessions.adaAccessToken)));
        expect(output, isNot(contains(AuthTestSessions.adaRefreshToken)));
      });

      test(
        'When two sign-outs are asked for at once, '
        'Then the session ends once, and its tokens are revoked once',
        () async {
          // Given
          // When
          await Future.wait([harness.signOut(), harness.signOut()]);
          await pumpEventQueue();
          // Then
          expect(harness.states, [const Unauthenticated()]);
          expect(harness.events, [ended]);
          expect(harness.source.revokeCalls, hasLength(1));
        },
      );

      test("When the stored session can't be deleted, "
          'Then the session still ends for this run, with a warning, and its '
          'tokens are revoked', () async {
        // Given
        harness.store.failDeletesWith = StorageExceptionType.undeletable;
        // When
        await harness.signOut();
        await pumpEventQueue();
        // Then
        expect(harness.keeper.current, isNull);
        expect(harness.states, [const Unauthenticated()]);
        expect(
          harness.logs.where((entry) => entry.level == LogLevel.warning),
          hasLength(1),
        );
        expect(harness.source.revokeCalls, hasLength(1));
      });

      test('When grace signs in after the sign-out, '
          "Then Authenticated with Grace's identity is published", () async {
        // Given
        await harness.signOut();
        harness.source.answerSignIn(
          const Ok(
            AuthTokenModel(
              accessToken: 'at-grace',
              accessTokenLifetimeSeconds: 900,
              refreshToken: 'rt-grace',
              refreshTokenLifetimeSeconds: 3600,
              user: AuthUserModel(
                userId: 'u-8b41d7c3',
                displayName: 'Grace Demo',
                email: 'grace@example.com',
              ),
            ),
          ),
        );
        // When
        await harness.signIn(
          const AuthCredentials(username: 'grace', password: 'demo-pass-2'),
        );
        await pumpEventQueue();
        // Then
        expect(harness.states, const [
          Unauthenticated(),
          Authenticated(AuthTestSessions.graceIdentity),
        ]);
        // When
        await harness.signOut();
        await pumpEventQueue();
        // Then
        expect(harness.states.last, const Unauthenticated());
        expect(harness.source.revokeCalls, hasLength(2));
      });
    });

    group('Given a revocation that never completes', () {
      test('When the user signs out, '
          'Then Unauthenticated is published and the sign-out completes within '
          '2 s', () {
        fakeAsync((async) {
          // Given
          final harness = AuthRenewalHarness(variant)..restoreAda();
          async.flushMicrotasks();
          harness.source.answerRevokeNever();
          var completed = false;
          // When
          unawaited(harness.signOut().then((_) => completed = true));
          async.elapse(const Duration(seconds: 2));
          // Then
          expect(harness.source.revokeCalls, hasLength(1));
          expect(harness.states.last, const Unauthenticated());
          expect(completed, isTrue);
        });
      });
    });

    group('Given the user is signed out', () {
      test('When a sign-out is asked for, '
          'Then nothing is published, deleted, or revoked', () async {
        // Given
        final harness = AuthRenewalHarness(variant)
          ..keeper.completeRestore(null);
        await pumpEventQueue();
        harness.events.clear();
        harness.states.clear();
        // When
        await harness.signOut();
        await pumpEventQueue();
        // Then
        expect(harness.states, isEmpty);
        expect(harness.events, isEmpty);
        expect(harness.store.calls, isEmpty);
        expect(harness.source.revokeCalls, isEmpty);
      });
    });
  });
}
