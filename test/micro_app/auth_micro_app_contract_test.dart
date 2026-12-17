// Feature: The auth micro app's contract with its host
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/l10n/auth_localizations.dart';
import 'package:auth_microapp/src/presentation/sign_in/auth_sign_in_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_probe_micro_app.dart';
import '../support/auth_test_host.dart';
import '../support/auth_test_sessions.dart';
import '../support/auth_test_state_adapters.dart';
import '../support/auth_test_store.dart';
import '../support/scripted_remote_data_source.dart';

void main() {
  AuthMicroApp createAuth() =>
      AuthMicroApp(stateAdapter: AuthTestStateAdapters.riverpod);

  AuthTestStore storeWithSession() {
    final session = AuthTestSessions.ada(now: DateTime.now());
    return AuthTestStore()
      ..values[AuthSessionLocalStore.key] = AuthTestSessions.stored(session);
  }

  group('Given a new auth micro app', () {
    test('When its declaration is read, '
        'Then it has the id auth, the stored key auth.session, '
        'the English texts, and no widget endpoints', () {
      // Given
      final auth = createAuth();
      // When
      final id = auth.id;
      // Then
      expect(id, 'auth');
      expect(AuthMicroApp.microAppId, 'auth');
      expect(auth.storedKeys, {'auth.session'});
      expect(auth.localizationsDelegates, [AuthLocalizations.delegate]);
      expect(auth.widgetEndpoints, isEmpty);
    });

    test('When its routes are read, '
        'Then the only one is the sign-in page, which needs no sign-in', () {
      // Given
      final auth = createAuth();
      // When
      final routes = auth.routes;
      // Then
      expect(routes, hasLength(1));
      final route = routes.single as MicroAppRoute;
      expect(route.path, '/auth/sign-in');
      expect(route.requiresAuthentication, isFalse);
      expect(route.presentation, RoutePresentation.page);
      expect(route.routes, isEmpty);
    });

    test(
      'When the host reads its pieces before Core starts, '
      'Then the sign-in path is set and the session stream is one object',
      () {
        // Given
        final auth = createAuth();
        // When
        final first = auth.sessionChanges;
        final second = auth.sessionChanges;
        // Then
        expect(auth.signInPath, '/auth/sign-in');
        expect(AuthMicroApp.signInRoutePath, '/auth/sign-in');
        expect(identical(first, second), isTrue);
      },
    );
  });

  group('Given Core started in development with an empty store', () {
    testWidgets('When startup settles, '
        'Then the guard shows the sign-in screen, and the restore read the '
        'store registered under auth', (tester) async {
      // Given
      // When
      final host = await AuthTestHost.start(tester);
      // Then
      expect(find.byType(AuthSignInScreen), findsOneWidget);
      expect(find.text(AuthProbeMicroApp.homeTitle), findsNothing);
      expect(host.store.calls, ['read auth.session']);
      expect(host.probe.context.session.current, const Unauthenticated());
      expect(host.startupExceptions, isEmpty);
    });

    testWidgets('When the injector is read under auth, '
        'Then it holds the demo data source the auth micro app registered, '
        'with 60-second access tokens and 5-minute refresh tokens', (
      tester,
    ) async {
      // Given
      await AuthTestHost.start(tester);
      // When
      final dataSource = Injector.I.get<AuthRemoteDataSource>(
        instanceName: AuthMicroApp.microAppId,
      );
      // Then
      expect(dataSource, isA<AuthDemoRemoteDataSource>());
      final demo = dataSource! as AuthDemoRemoteDataSource;
      expect(demo.accessTokenLifetime, const Duration(seconds: 60));
      expect(demo.refreshTokenLifetime, const Duration(minutes: 5));
    });

    testWidgets('When a test registered its own data source first, '
        'Then the auth micro app keeps it under auth, after every restart', (
      tester,
    ) async {
      // Given
      final replacement = ScriptedRemoteDataSource();
      final host = await AuthTestHost.start(tester, dataSource: replacement);
      // When
      await host.restart(tester);
      // Then
      expect(
        Injector.I.get<AuthRemoteDataSource>(
          instanceName: AuthMicroApp.microAppId,
        ),
        same(replacement),
      );
    });
  });

  group('Given a stored session in the store registered under auth', () {
    testWidgets('When Core starts, '
        'Then the restored session reaches Core within 1 s, before the first '
        'screen, and the probe opens signed in', (tester) async {
      // Given
      final store = storeWithSession();
      final identity = AuthTestSessions.ada(now: DateTime.now()).identity;
      // When
      final host = await AuthTestHost.start(tester, store: store);
      // Then
      expect(host.startupDuration, lessThan(const Duration(seconds: 1)));
      expect(host.probe.context.session.current, Authenticated(identity));
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      expect(find.byType(AuthSignInScreen), findsNothing);
      expect(store.calls, ['read auth.session']);
    });

    testWidgets('When the app restarts, '
        'Then the auth micro app is disposed, initializes again, and restores '
        'the session again', (tester) async {
      // Given
      final store = storeWithSession();
      final identity = AuthTestSessions.ada(now: DateTime.now()).identity;
      final host = await AuthTestHost.start(tester, store: store);
      // When
      await host.restart(tester);
      // Then
      expect(host.startCount, 2);
      expect(store.calls, ['read auth.session', 'read auth.session']);
      expect(host.probe.context.session.current, Authenticated(identity));
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
    });
  });

  group('Given a probe whose first initialize fails', () {
    testWidgets('When the user taps Try again, '
        'Then Core starts again, the auth micro app initializes again, and '
        'the sign-in screen shows', (tester) async {
      // Given
      final host = await AuthTestHost.start(
        tester,
        probe: AuthProbeMicroApp(failFirstInitialize: true),
      );
      expect(find.text('Startup failed'), findsOneWidget);
      // When
      await host.retry(tester);
      // Then
      expect(host.probe.initializeCount, 2);
      expect(host.store.calls, ['read auth.session', 'read auth.session']);
      expect(find.byType(AuthSignInScreen), findsOneWidget);
      expect(host.probe.context.session.current, const Unauthenticated());
    });
  });

  group('Given the demo data source in production', () {
    testWidgets('When Core starts, '
        'Then startup stops with AuthDemoDataSourceInProductionException '
        'before the store is touched', (tester) async {
      // Given
      // When
      final host = await AuthTestHost.start(
        tester,
        environment: AppInfoEnvironment.production,
      );
      // Then
      expect(
        host.startupExceptions.single,
        isA<AuthDemoDataSourceInProductionException>(),
      );
      expect(host.store.calls, isEmpty);
      expect(find.text('Startup failed'), findsOneWidget);
      expect(find.byType(AuthSignInScreen), findsNothing);
    });
  });

  group('Given a test data source registered before the auth micro app', () {
    testWidgets('When Core starts in production, '
        'Then the auth micro app uses it instead of the demo, and starts', (
      tester,
    ) async {
      // Given
      final dataSource = ScriptedRemoteDataSource();
      // When
      final host = await AuthTestHost.start(
        tester,
        dataSource: dataSource,
        environment: AppInfoEnvironment.production,
      );
      // Then
      expect(host.startupExceptions, isEmpty);
      expect(host.store.calls, ['read auth.session']);
      expect(find.byType(AuthSignInScreen), findsOneWidget);
    });
  });
}
