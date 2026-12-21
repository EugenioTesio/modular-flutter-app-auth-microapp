// Feature: Renew the access token and retry once when a call comes back
// unauthorized
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/data_source_variants.dart';
import '../../support/recorded_output.dart';
import '../../support/recording_api_call_handler.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late AuthRenewalHarness harness;

    setUp(() => harness = AuthRenewalHarness(variant));

    /// Sends a call through `onRequest`, as Core does, and returns it with the
    /// token it was given.
    Future<ApiCall> sent({String? owner = 'probe'}) async {
      final call = AuthRenewalHarness.newCall(owner: owner);
      await harness.request(call);
      return call;
    }

    group('Given a call that carries the current access token', () {
      setUp(() => harness.restoreAda());

      test('When it comes back unauthorized, '
          'Then the tokens are renewed and the call is retried', () async {
        // Given
        final call = await sent();
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.retry);
        expect(harness.source.renewCalls, [AuthTestSessions.adaRefreshToken]);
        expect(
          harness.keeper.current?.tokens.accessToken,
          harness.source.tokenAnswers.last.accessToken,
        );
      });

      test('When the retry goes out, '
          'Then it carries the renewed token', () async {
        // Given
        final call = await sent();
        await harness.fail(call);
        final retry = ApiCall(
          method: call.method,
          uri: call.uri,
          owner: call.owner,
          isRetry: true,
        );
        // When
        final result = await harness.request(retry);
        // Then
        expect(result, isA<Ok<void, ApiException>>());
        expect(retry.headers, {
          'Authorization':
              'Bearer ${harness.source.tokenAnswers.last.accessToken}',
        });
      });

      test('When it fails with another exception, '
          'Then the exception goes on and nothing is renewed', () async {
        // Given
        final call = await sent();
        // When
        final decision = await harness.fail(
          call,
          exception: const ApiException(type: ApiExceptionType.serverError),
        );
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
      });

      test('When the renewal is refused, '
          'Then the session ends as rejected and the 401 goes on', () async {
        // Given
        final call = await sent();
        harness.source.answerRenew(
          const Err(AuthException(type: AuthExceptionType.tokenRejected)),
        );
        // When
        final decision = await harness.fail(call);
        await pumpEventQueue();
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.keeper.current, isNull);
        expect(
          harness.events.last,
          const AuthSessionEndedEvent(AuthSessionEndReason.rejected),
        );
      });

      test("When the renewal can't reach the backend, "
          'Then the 401 goes on and the session stays', () async {
        // Given
        final call = await sent();
        harness.source.answerRenew(
          const Err(AuthException(type: AuthExceptionType.unreachable)),
        );
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.keeper.current, isNotNull);
      });

      test('When the user signs out while the renewal runs, '
          'Then the renewal is discarded and the 401 goes on', () async {
        // Given
        final call = await sent();
        final answer = harness.source.holdRenew();
        final decision = harness.fail(call);
        await pumpEventQueue();
        // When
        await harness.endSession(AuthSessionEndReason.signedOut);
        answer.complete();
        // Then
        expect(await decision, RecordedApiCallDecision.next);
        expect(harness.keeper.current, isNull);
      });

      test('When another call already renewed the tokens, '
          'Then it is retried with no second renewal', () async {
        // Given
        final call = await sent();
        await harness.renewTokens();
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.retry);
        expect(harness.source.renewCalls, hasLength(1));
      });

      test('When the refresh token expired before the 401 came back, '
          'Then the session ends as expired and the 401 goes on', () async {
        // Given
        final call = await sent();
        harness.clock.advance(const Duration(days: 30));
        // When
        final decision = await harness.fail(call);
        await pumpEventQueue();
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
        expect(
          harness.events.last,
          const AuthSessionEndedEvent(AuthSessionEndReason.expired),
        );
      });

      test('When the user signed out and back in before the 401 came back, '
          'Then the 401 goes on and nothing is renewed', () async {
        // Given
        final call = await sent();
        await harness.endSession(AuthSessionEndReason.signedOut);
        harness.keeper.begin(AuthTestSessions.grace(now: harness.clock.now()));
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
      });
    });

    group('Given calls that get no retry', () {
      setUp(() => harness.restoreAda());

      test("When the auth micro app's own call comes back unauthorized, "
          'Then the 401 goes on', () async {
        // Given
        final call = await sent(owner: 'auth');
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
      });

      test('When a retried call comes back unauthorized again, '
          'Then the 401 goes on', () async {
        // Given
        final retry = ApiCall(
          method: ApiMethod.get,
          uri: Uri.parse('https://api.example.test/me'),
          owner: 'probe',
          isRetry: true,
        );
        await harness.request(retry);
        // When
        final decision = await harness.fail(retry);
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
      });

      test('When a call this interceptor gave no token comes back '
          'unauthorized, Then the 401 goes on', () async {
        // Given
        final call = AuthRenewalHarness.newCall();
        // When
        final decision = await harness.fail(call);
        // Then
        expect(decision, RecordedApiCallDecision.next);
        expect(harness.source.renewCalls, isEmpty);
      });
    });

    group('Given 10 calls that carry the same access token', () {
      test('When all come back unauthorized together, '
          'Then exactly 1 renewal is sent and every call is retried', () async {
        // Given
        harness.restoreAda();
        final calls = [for (var i = 0; i < 10; i++) await sent()];
        final answer = harness.source.holdRenew();
        // When
        final decisions = [for (final call in calls) harness.fail(call)];
        await pumpEventQueue();
        answer.complete();
        // Then
        expect(
          await Future.wait(decisions),
          everyElement(RecordedApiCallDecision.retry),
        );
        expect(harness.source.renewCalls, hasLength(1));
      });
    });

    group('Given a 401 that renews the tokens', () {
      test('When everything the auth micro app wrote is read, '
          'Then no token appears in a log, an analytics event, a state, an '
          'event, or a decision', () async {
        // Given
        harness.restoreAda();
        final call = await sent();
        final handler = RecordingApiCallErrorHandler();
        // When
        await harness.interceptor.onError(
          call,
          const ApiException(type: ApiExceptionType.unauthorized),
          handler,
        );
        await pumpEventQueue();
        // Then
        final written = RecordedOutput.textOf([
          ...harness.logs,
          ...harness.analyticsEvents,
          ...harness.states,
          ...harness.events,
          ...handler.decisions,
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
      });
    });
  });
}
