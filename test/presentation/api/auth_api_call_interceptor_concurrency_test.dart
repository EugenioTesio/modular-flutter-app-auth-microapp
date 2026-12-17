// Feature: One renewal for every call that needs one
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_renewal_harness.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    group('Given a session whose access token is no longer usable', () {
      test('When 10 calls start together, '
          'Then exactly 1 renewal is sent, and every call carries the new '
          'token', () async {
        // Given
        final harness = AuthRenewalHarness(variant)
          ..restoreAda(accessTokenLifetime: Duration.zero);
        final answer = harness.source.holdRenew();
        final apiCalls = [
          for (var i = 0; i < 10; i++) AuthRenewalHarness.newCall(),
        ];
        // When
        final calls = [
          for (final apiCall in apiCalls) harness.request(apiCall),
        ];
        await pumpEventQueue();
        answer.complete();
        final results = await Future.wait(calls);
        // Then
        expect(harness.source.renewCalls, hasLength(1));
        expect(results, everyElement(isA<Ok<void, ApiException>>()));
        expect(
          apiCalls.map((apiCall) => apiCall.headers),
          everyElement({
            'Authorization':
                'Bearer ${harness.source.tokenAnswers.last.accessToken}',
          }),
        );
      });
    });
  });
}
