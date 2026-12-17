// Feature: Sign out from any micro app
import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/presentation/inter_module/auth_sign_out_endpoint_provider.dart';
import 'package:auth_microapp/src/presentation/sign_in/auth_sign_in_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_probe_micro_app.dart';
import '../../support/auth_renewal_harness.dart';
import '../../support/auth_test_host.dart';
import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_state_adapters.dart';
import '../../support/auth_test_store.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    const signOutEndpoint = InterModuleEndpoint(url: '/auth/v1/sign-out');

    group('Given the sign-out endpoint', () {
      test('When the auth micro app declares its data endpoints, '
          'Then the only one is /auth/v1/sign-out, with no parameters', () {
        // Given
        final auth = AuthMicroApp(stateAdapter: AuthTestStateAdapters.riverpod);
        // When
        final endpoints = auth.dataEndpoints;
        // Then
        final endpoint = endpoints.single.endpoint;
        expect(endpoint.url, '/auth/v1/sign-out');
        expect(endpoint.requiredParameters, isEmpty);
      });

      test('When it is requested before the session is restored, '
          'Then it answers only after the restore', () async {
        // Given
        final auth = AuthMicroApp(stateAdapter: AuthTestStateAdapters.riverpod);
        var answered = false;
        // When
        unawaited(
          auth.dataEndpoints.single
              .handle(const {})
              .then((_) => answered = true),
        );
        await pumpEventQueue();
        // Then
        expect(answered, isFalse);
      });

      test(
        "When it is requested and the revocation doesn't answer, "
        'Then it answers success once Unauthenticated is published',
        () async {
          // Given
          final harness = AuthRenewalHarness(variant)..restoreAda();
          harness.source.answerRevokeNever();
          final provider = AuthSignOutEndpointProvider(harness.signOut.call);
          // When
          final response = await provider.handle(const {});
          // Then
          expect(harness.keeper.sessionState.value, const Unauthenticated());
          expect(harness.source.revokeCalls, hasLength(1));
          expect(response.isSuccess, isTrue);
          expect(response.data, isEmpty);
        },
      );

      test('When it is requested while signed out, '
          'Then it answers success and revokes nothing', () async {
        // Given
        final harness = AuthRenewalHarness(variant)
          ..keeper.completeRestore(null);
        final provider = AuthSignOutEndpointProvider(harness.signOut.call);
        // When
        final response = await provider.handle(const {});
        // Then
        expect(response.isSuccess, isTrue);
        expect(response.data, isEmpty);
        expect(harness.source.revokeCalls, isEmpty);
      });
    });

    group('Given a signed-in user on another micro app, on the real Core', () {
      testWidgets('When that micro app requests the sign-out endpoint, '
          'Then it gets success, and the guard opens the sign-in screen', (
        tester,
      ) async {
        // Given
        final store = AuthTestStore()
          ..values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
            AuthTestSessions.ada(now: DateTime.now()),
          );
        final source = variant.create()..answerRevokeNever();
        final host = await AuthTestHost.start(
          tester,
          store: store,
          dataSource: source,
        );
        expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
        // When
        final response = await tester.runAsync(
          () => host.probe.context.communication.request(
            endpoint: signOutEndpoint,
          ),
        );
        await tester.pumpAndSettle();
        // Then
        expect(response!.isSuccess, isTrue);
        expect(response.data, isEmpty);
        expect(host.probe.context.session.current, const Unauthenticated());
        expect(find.byType(AuthSignInScreen), findsOneWidget);
        expect(store.values, isEmpty);
        expect(source.revokeCalls, hasLength(1));
      });
    });
  });
}
