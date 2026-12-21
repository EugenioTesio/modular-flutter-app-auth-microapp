// Feature: Give backend calls the access token
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/data_source_variants.dart';
import '../../support/recorded_output.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late AuthRenewalHarness harness;
    late Map<String, String> headers;

    setUp(() {
      harness = AuthRenewalHarness(variant);
      headers = {};
    });

    Future<Result<void, ApiException>> call({String? owner = 'probe'}) {
      final apiCall = AuthRenewalHarness.newCall(owner: owner);
      headers = apiCall.headers;
      return harness.request(apiCall);
    }

    Matcher isErr(ApiExceptionType type) => isA<Err<void, ApiException>>()
        .having((err) => err.exception.type, 'type', type);

    group('Given the session is not restored yet', () {
      test("When the auth micro app's own call goes through, "
          'Then it passes unchanged without waiting', () async {
        // Given
        // When
        final result = await call(owner: 'auth');
        // Then
        expect(result, isA<Ok<void, ApiException>>());
        expect(headers, isEmpty);
        expect(harness.source.renewCalls, isEmpty);
      });

      test('When another call goes through, '
          'Then it waits for the restore before deciding', () async {
        // Given
        var done = false;
        // When
        final result = call().whenComplete(() => done = true);
        await pumpEventQueue();
        // Then
        expect(done, isFalse);
        // When
        harness.restoreAda();
        await result;
        // Then
        expect(
          headers['Authorization'],
          'Bearer ${AuthTestSessions.adaAccessToken}',
        );
      });
    });

    group('Given the user is signed out', () {
      test('When a call goes through, '
          'Then it passes with no token', () async {
        // Given
        harness.keeper.completeRestore(null);
        // When
        final result = await call();
        // Then
        expect(result, isA<Ok<void, ApiException>>());
        expect(headers, isEmpty);
      });
    });

    group('Given a signed-in session', () {
      test("When the access token lasts more than 30 seconds more, "
          'Then the call carries it, with no renewal', () async {
        // Given
        harness.restoreAda();
        harness.clock.advance(const Duration(minutes: 14));
        // When
        final result = await call(owner: null);
        // Then
        expect(result, isA<Ok<void, ApiException>>());
        expect(headers, {
          'Authorization': 'Bearer ${AuthTestSessions.adaAccessToken}',
        });
        expect(harness.source.renewCalls, isEmpty);
      });

      test("When the auth micro app's own call goes through, "
          'Then it passes unchanged', () async {
        // Given
        harness.restoreAda();
        // When
        final result = await call(owner: 'auth');
        // Then
        expect(result, isA<Ok<void, ApiException>>());
        expect(headers, isEmpty);
      });

      test(
        'When the access token expires within 30 seconds, '
        'Then the tokens are renewed and the call carries the new one',
        () async {
          // Given
          harness.restoreAda();
          harness.clock.advance(const Duration(minutes: 14, seconds: 31));
          // When
          final result = await call();
          // Then
          expect(result, isA<Ok<void, ApiException>>());
          expect(headers, {
            'Authorization':
                'Bearer ${harness.source.tokenAnswers.last.accessToken}',
          });
          expect(harness.source.renewCalls, [AuthTestSessions.adaRefreshToken]);
        },
      );

      test('When the refresh token has expired, '
          'Then the session ends as expired, and the call stops as '
          'unauthorized', () async {
        // Given
        harness.restoreAda(refreshTokenLifetime: const Duration(minutes: 5));
        harness.clock.advance(const Duration(minutes: 5));
        // When
        final result = await call();
        await pumpEventQueue();
        // Then
        expect(result, isErr(ApiExceptionType.unauthorized));
        expect(headers, isEmpty);
        expect(harness.keeper.sessionState.value, const Unauthenticated());
        expect(harness.store.values, isEmpty);
        expect(
          harness.events.last,
          const AuthSessionEndedEvent(AuthSessionEndReason.expired),
        );
        expect(harness.source.renewCalls, isEmpty);
      });

      test('When the renewal is refused, '
          'Then the session ends and the call stops as unauthorized', () async {
        // Given
        harness.restoreAda(accessTokenLifetime: Duration.zero);
        harness.source.answerRenew(
          const Err(AuthException(type: AuthExceptionType.tokenRejected)),
        );
        // When
        final result = await call();
        // Then
        expect(result, isErr(ApiExceptionType.unauthorized));
        expect(harness.keeper.current, isNull);
      });

      test("When the renewal can't reach the backend, "
          'Then the call stops as noConnectivity, the session stays, and the '
          'next call renews again', () async {
        // Given
        harness.restoreAda(accessTokenLifetime: Duration.zero);
        harness.source.answerRenew(
          const Err(AuthException(type: AuthExceptionType.unreachable)),
        );
        // When
        final first = await call();
        // Then
        expect(first, isErr(ApiExceptionType.noConnectivity));
        expect(headers, isEmpty);
        expect(harness.keeper.current, isNotNull);
        // When
        final second = await call();
        // Then
        expect(second, isA<Ok<void, ApiException>>());
        expect(harness.source.renewCalls, hasLength(2));
        expect(headers, {
          'Authorization':
              'Bearer ${harness.source.tokenAnswers.last.accessToken}',
        });
      });

      for (final (type, apiException, expected) in [
        (
          AuthExceptionType.unreachable,
          const ApiException(type: ApiExceptionType.timeout),
          ApiExceptionType.timeout,
        ),
        (AuthExceptionType.backendError, null, ApiExceptionType.serverError),
        (
          AuthExceptionType.backendError,
          const ApiException(
            type: ApiExceptionType.serverError,
            statusCode: 503,
          ),
          ApiExceptionType.serverError,
        ),
      ]) {
        test('When the renewal answers ${type.name} with '
            '${apiException?.type.name ?? 'no API exception'}, '
            'Then the call stops with ${expected.name}, and the session '
            'stays', () async {
          // Given
          harness.restoreAda(accessTokenLifetime: Duration.zero);
          harness.source.answerRenew(
            Err(AuthException(type: type, apiException: apiException)),
          );
          // When
          final result = await call();
          // Then
          expect(result, isErr(expected));
          if (apiException != null) {
            expect((result as Err<void, ApiException>).exception, apiException);
          }
          expect(harness.keeper.current, isNotNull);
        });
      }

      test('When calls carry tokens and renew them, '
          'Then no token appears in a log, an analytics event, a state, an '
          'event, or a result', () async {
        // Given
        harness.restoreAda(accessTokenLifetime: Duration.zero);
        // When
        final results = [await call(), await call()];
        await pumpEventQueue();
        // Then
        final written = RecordedOutput.textOf([
          ...harness.logs,
          ...harness.analyticsEvents,
          ...harness.states,
          ...harness.events,
          ...results,
          harness.keeper.current,
        ]);
        for (final token in [
          AuthTestSessions.adaAccessToken,
          AuthTestSessions.adaRefreshToken,
          for (final answer in harness.source.tokenAnswers) ...[
            answer.accessToken,
            answer.refreshToken!,
          ],
        ]) {
          expect(written, isNot(contains(token)));
        }
        expect(
          harness.logs.map((entry) => entry.message),
          contains('Access token renewed'),
        );
      });
    });
  });
}
