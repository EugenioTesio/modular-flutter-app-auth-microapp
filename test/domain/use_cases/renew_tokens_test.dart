// Feature: Renew the session's tokens
import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/domain/use_cases/renew_tokens.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late AuthRenewalHarness harness;

    setUp(() {
      harness = AuthRenewalHarness(variant);
      harness.restoreAda();
    });

    void expectEndedAsRejected() {
      expect(harness.keeper.current, isNull);
      expect(harness.keeper.sessionState.value, const Unauthenticated());
      expect(harness.store.values, isEmpty);
      expect(
        harness.events.last,
        const AuthSessionEndedEvent(AuthSessionEndReason.rejected),
      );
    }

    group('Given a signed-in session', () {
      test('When the renewal answers a new refresh token, '
          'Then it is stored with its full lifetime', () async {
        // Given
        final now = harness.clock.now();
        // When
        final outcome = await harness.renewTokens();
        await pumpEventQueue();
        // Then
        final renewed = (outcome as AuthRenewalSucceeded).session;
        final answer = harness.source.tokenAnswers.last;
        expect(renewed.tokens.accessToken, answer.accessToken);
        expect(renewed.tokens.refreshToken, answer.refreshToken);
        expect(
          renewed.tokens.refreshTokenExpiresAt,
          now.add(Duration(seconds: answer.refreshTokenLifetimeSeconds!)),
        );
        expect(harness.keeper.current, renewed);
        expect(
          harness.store.values[AuthSessionLocalStore.key],
          AuthTestSessions.stored(renewed),
        );
        expect(
          harness.events.last,
          const AuthTokensRenewedEvent(refreshTokenRotated: true),
        );
      });

      test('When the renewal answers no refresh token, '
          'Then the current one and its expiry are kept', () async {
        // Given
        final before = harness.keeper.current!;
        harness.source.answerRenew(
          const Ok(
            AuthTokenModel(
              accessToken: 'at-3',
              accessTokenLifetimeSeconds: 900,
            ),
          ),
        );
        // When
        final outcome = await harness.renewTokens();
        await pumpEventQueue();
        // Then
        final renewed = (outcome as AuthRenewalSucceeded).session;
        expect(renewed.tokens.accessToken, 'at-3');
        expect(renewed.tokens.refreshToken, before.tokens.refreshToken);
        expect(
          renewed.tokens.refreshTokenExpiresAt,
          before.tokens.refreshTokenExpiresAt,
        );
        expect(
          harness.events.last,
          const AuthTokensRenewedEvent(refreshTokenRotated: false),
        );
      });

      test('When the renewal answers new identity details for the same user, '
          'Then Authenticated with the new identity is published', () async {
        // Given
        const user = AuthUserModel(
          userId: 'u-1f6c0a2e',
          displayName: 'Ada Lovelace',
          email: 'ada.lovelace@example.com',
        );
        harness.source.answerRenew(
          const Ok(
            AuthTokenModel(
              accessToken: 'at-3',
              accessTokenLifetimeSeconds: 900,
              user: user,
            ),
          ),
        );
        // When
        await harness.renewTokens();
        await pumpEventQueue();
        // Then
        expect(
          harness.keeper.sessionState.value,
          const Authenticated(
            UserIdentity(
              userId: 'u-1f6c0a2e',
              displayName: 'Ada Lovelace',
              email: 'ada.lovelace@example.com',
            ),
          ),
        );
      });

      test('When the renewal answers another user id, '
          'Then the session ends as rejected', () async {
        // Given
        harness.source.answerRenew(
          const Ok(
            AuthTokenModel(
              accessToken: 'at-3',
              accessTokenLifetimeSeconds: 900,
              user: AuthUserModel(userId: 'u-someone-else'),
            ),
          ),
        );
        // When
        final outcome = await harness.renewTokens();
        await pumpEventQueue();
        // Then
        expect(outcome, isA<AuthRenewalRejected>());
        expectEndedAsRejected();
      });

      for (final type in [
        AuthExceptionType.tokenRejected,
        AuthExceptionType.invalidCredentials,
        AuthExceptionType.accountLocked,
      ]) {
        test('When the renewal answers ${type.name}, '
            'Then the session ends as rejected', () async {
          // Given
          harness.source.answerRenew(Err(AuthException(type: type)));
          // When
          final outcome = await harness.renewTokens();
          await pumpEventQueue();
          // Then
          expect(outcome, isA<AuthRenewalRejected>());
          expectEndedAsRejected();
        });
      }

      for (final type in [
        AuthExceptionType.unreachable,
        AuthExceptionType.backendError,
      ]) {
        test(
          'When the renewal answers ${type.name}, '
          'Then the session stays, and the outcome carries the exception',
          () async {
            // Given
            final before = harness.keeper.current;
            final exception = AuthException(type: type);
            harness.source.answerRenew(Err(exception));
            // When
            final outcome = await harness.renewTokens();
            await pumpEventQueue();
            // Then
            expect(
              outcome,
              isA<AuthRenewalUnavailable>().having(
                (unavailable) => unavailable.exception,
                'exception',
                exception,
              ),
            );
            expect(harness.keeper.current, before);
            expect(harness.store.values, isNotEmpty);
          },
        );
      }

      test('When a second renewal starts while one is in flight, '
          'Then only one is sent, and both get its outcome', () async {
        // Given
        final answer = harness.source.holdRenew();
        // When
        final first = harness.renewTokens();
        final second = harness.renewTokens();
        answer.complete();
        final outcomes = await Future.wait([first, second]);
        // Then
        expect(harness.source.renewCalls, hasLength(1));
        expect(identical(outcomes.first, outcomes.last), isTrue);
        // When
        await harness.renewTokens();
        // Then
        expect(harness.source.renewCalls, hasLength(2));
      });

      test('When the session ends while the renewal is in flight, '
          "Then the answer is discarded, nothing is stored, and the answer's "
          'tokens are revoked', () async {
        // Given
        final answer = harness.source.holdRenew();
        final renewal = harness.renewTokens();
        await pumpEventQueue();
        await harness.endSession(AuthSessionEndReason.signedOut);
        harness.store.calls.clear();
        // When
        answer.complete();
        final outcome = await renewal;
        await pumpEventQueue();
        // Then
        expect(outcome, isA<AuthRenewalDiscarded>());
        expect(harness.store.calls, isEmpty);
        expect(harness.keeper.current, isNull);
        expect(harness.source.revokeCalls, [
          (
            accessToken: harness.source.tokenAnswers.last.accessToken,
            refreshToken: harness.source.tokenAnswers.last.refreshToken!,
          ),
        ]);
        expect(harness.events.last, const AuthLateRenewalDiscardedEvent());
      });
    });

    group('Given the user is signed out', () {
      test('When a renewal is asked for, '
          'Then nothing is sent, and it is discarded', () async {
        // Given
        unawaited(harness.endSession(AuthSessionEndReason.signedOut));
        await pumpEventQueue();
        // When
        final outcome = await harness.renewTokens();
        // Then
        expect(outcome, isA<AuthRenewalDiscarded>());
        expect(harness.source.renewCalls, isEmpty);
      });
    });
  });
}
