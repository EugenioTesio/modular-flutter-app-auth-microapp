// Feature: One renewal for every call that needs one
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  group('Given a session whose access token is no longer usable', () {
    test('When 10 calls start together, '
        'Then exactly 1 renewal is sent, and every call carries the new '
        'token', () async {
      // Given
      final harness = AuthRenewalHarness()
        ..restoreAda(accessTokenLifetime: Duration.zero);
      final answer = harness.source.answerRenewLater();
      final apiCalls = [
        for (var i = 0; i < 10; i++) AuthRenewalHarness.newCall(),
      ];
      // When
      final calls = [for (final apiCall in apiCalls) harness.request(apiCall)];
      await pumpEventQueue();
      answer.complete(
        const Ok(ScriptedRemoteDataSource.defaultRenewTokenModel),
      );
      final results = await Future.wait(calls);
      // Then
      expect(harness.source.renewCalls, hasLength(1));
      expect(results, everyElement(isA<Ok<void, ApiException>>()));
      expect(
        apiCalls.map((apiCall) => apiCall.headers),
        everyElement({'Authorization': 'Bearer scripted-at-2'}),
      );
    });
  });
}
