// Feature: Discard a renewal that answers after the session ended
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late AuthRenewalHarness harness;

    setUp(() {
      harness = AuthRenewalHarness(variant)
        ..restoreAda(accessTokenLifetime: const Duration(seconds: 10));
    });

    ({String accessToken, String refreshToken}) lateTokens() => (
      accessToken: harness.source.tokenAnswers.single.accessToken,
      refreshToken: harness.source.tokenAnswers.single.refreshToken!,
    );
    const adaTokens = (
      accessToken: AuthTestSessions.adaAccessToken,
      refreshToken: AuthTestSessions.adaRefreshToken,
    );

    void expectStopped(
      List<ApiCall> calls,
      List<Result<void, ApiException>> results,
    ) {
      for (final result in results) {
        expect(
          result,
          isA<Err<void, ApiException>>().having(
            (err) => err.exception.type,
            'type',
            ApiExceptionType.unauthorized,
          ),
        );
      }
      for (final call in calls) {
        expect(call.headers, isNot(contains('Authorization')));
      }
    }

    group('Given three calls waiting for a renewal in flight', () {
      test('When the user signs out before the renewal answers, '
          'Then the answer is discarded and revoked, every call stops as '
          'unauthorized, and the user stays signed out', () async {
        // Given
        final answer = harness.source.holdRenew();
        final calls = [
          for (var i = 0; i < 3; i++) AuthRenewalHarness.newCall(),
        ];
        final pending = Future.wait(calls.map(harness.request));
        await pumpEventQueue();
        expect(harness.source.renewCalls, hasLength(1));
        await harness.signOut();
        harness.store.calls.clear();
        // When
        answer.complete();
        final results = await pending;
        await pumpEventQueue();
        // Then
        expectStopped(calls, results);
        expect(harness.source.revokeCalls, [adaTokens, lateTokens()]);
        expect(harness.store.calls, isEmpty);
        expect(harness.store.values, isEmpty);
        expect(harness.events.last, const AuthLateRenewalDiscardedEvent());
        expect(harness.keeper.current, isNull);
        expect(harness.keeper.sessionState.value, const Unauthenticated());
      });

      test('When grace signs in before the renewal answers, '
          "Then the answer is discarded and revoked, and Grace's session "
          'survives', () async {
        // Given
        final answer = harness.source.holdRenew();
        final calls = [
          for (var i = 0; i < 3; i++) AuthRenewalHarness.newCall(),
        ];
        final pending = Future.wait(calls.map(harness.request));
        await pumpEventQueue();
        await harness.signOut();
        final grace = AuthTestSessions.grace(now: harness.clock.now());
        final storedGrace = AuthTestSessions.stored(grace);
        harness.store.values[AuthSessionLocalStore.key] = storedGrace;
        harness.keeper.begin(grace);
        harness.store.calls.clear();
        // When
        answer.complete();
        final results = await pending;
        await pumpEventQueue();
        // Then
        expectStopped(calls, results);
        expect(harness.source.revokeCalls, [adaTokens, lateTokens()]);
        expect(harness.store.calls, isEmpty);
        expect(harness.store.values[AuthSessionLocalStore.key], storedGrace);
        expect(harness.events.last, const AuthLateRenewalDiscardedEvent());
        expect(harness.keeper.current, grace);
        expect(
          harness.keeper.sessionState.value,
          const Authenticated(AuthTestSessions.graceIdentity),
        );
      });
    });
  });
}
