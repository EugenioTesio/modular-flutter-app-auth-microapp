// Feature: The auth micro app's session across checks, retries and restarts,
// in a store made with the host's state adapter
import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/presentation/sign_in/auth_sign_in_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_probe_micro_app.dart';
import '../support/auth_test_host.dart';
import '../support/auth_test_sessions.dart';
import '../support/auth_test_state_adapters.dart';
import '../support/auth_test_store.dart';
import '../support/controlled_clock.dart';
import '../support/recording_state_adapter.dart';
import '../support/scripted_remote_data_source.dart';

void main() {
  late ControlledClock clock;
  late AuthTestStore store;
  late AuthMicroApp auth;

  setUp(() {
    clock = ControlledClock();
    store = AuthTestStore();
    auth = AuthMicroApp(now: clock.now);
  });

  void storeSession({
    Duration refreshTokenLifetime = const Duration(minutes: 5),
  }) {
    store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
      AuthTestSessions.ada(
        now: clock.now(),
        refreshTokenLifetime: refreshTokenLifetime,
      ),
    );
  }

  Future<AuthTestHost> start(WidgetTester tester, {AuthProbeMicroApp? probe}) =>
      AuthTestHost.start(
        tester,
        auth: auth,
        store: store,
        probe: probe,
        dataSource: ScriptedRemoteDataSource(),
      );

  group('Given a signed-in user on the probe screen', () {
    testWidgets('When the expiry check runs after the refresh token expired, '
        "Then the session ends and Core's guard opens the sign-in screen", (
      tester,
    ) async {
      // Given
      storeSession();
      await start(tester);
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      clock.advance(const Duration(minutes: 6));
      // When
      await tester.runAsync(auth.checkSessionExpiry);
      await tester.pumpAndSettle();
      // Then
      expect(find.byType(AuthSignInScreen), findsOneWidget);
      expect(store.values, isEmpty);
    });

    testWidgets('When the expiry check runs while the refresh token is valid, '
        'Then the user stays on the probe screen', (tester) async {
      // Given
      storeSession(refreshTokenLifetime: const Duration(days: 30));
      await start(tester);
      clock.advance(const Duration(days: 1));
      // When
      await tester.runAsync(auth.checkSessionExpiry);
      await tester.pumpAndSettle();
      // Then
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      expect(store.values, isNotEmpty);
    });

    testWidgets('When the expiry check runs after Core was disposed, '
        'Then it waits for the next start, and checks the session then', (
      tester,
    ) async {
      // Given
      storeSession();
      final host = await start(tester);
      clock.advance(const Duration(minutes: 6));
      var disposed = false;
      unawaited(host.runtime.dispose().then((_) => disposed = true));
      while (!disposed) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
      // When
      var checked = false;
      unawaited(auth.checkSessionExpiry().then((_) => checked = true));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      // Then
      expect(checked, isFalse);
      // When
      storeSession();
      clock.advance(const Duration(minutes: 6));
      await tester.pumpWidget(const SizedBox.shrink());
      await AuthTestHost.start(
        tester,
        auth: auth,
        store: store,
        dataSource: ScriptedRemoteDataSource(),
      );
      // Then
      expect(checked, isTrue);
      expect(find.byType(AuthSignInScreen), findsOneWidget);
    });
  });

  for (final signedIn in [false, true]) {
    group('Given a startup that fails after the auth micro app restored '
        '${signedIn ? 'a stored session' : 'nothing'}', () {
      testWidgets('When the user taps Try again, '
          "Then Core's new listener first gets the current state, and the "
          '${signedIn ? 'probe' : 'sign-in'} screen opens', (tester) async {
        // Given
        if (signedIn) {
          storeSession(refreshTokenLifetime: const Duration(days: 30));
        }
        final host = await start(
          tester,
          probe: AuthProbeMicroApp(failFirstInitialize: true),
        );
        expect(host.startupExceptions, hasLength(1));
        expect(find.text('Startup failed'), findsOneWidget);
        // When
        await host.retry(tester);
        // Then
        expect(host.startupExceptions, hasLength(1));
        if (signedIn) {
          expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
        } else {
          expect(find.byType(AuthSignInScreen), findsOneWidget);
        }
      });
    });
  }

  group('Given a listener of sessionChanges', () {
    testWidgets('When Core is restarted, '
        'Then the stream never closes, and the listener gets the restored '
        'state again', (tester) async {
      // Given
      storeSession(refreshTokenLifetime: const Duration(days: 30));
      var closed = false;
      final states = <SessionState>[];
      final subscription = auth.sessionChanges.listen(
        states.add,
        onDone: () => closed = true,
      );
      addTearDown(subscription.cancel);
      final host = await start(tester);
      // When
      await host.restart(tester);
      // Then
      expect(closed, isFalse);
      expect(states.first, const Authenticated(AuthTestSessions.adaIdentity));
      expect(states.toSet(), {
        const Authenticated(AuthTestSessions.adaIdentity),
      });
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
    });
  });

  group('Given a host whose state adapter records the stores it makes', () {
    testWidgets('When Core starts and restarts, '
        "Then the auth micro app makes one session state store, with the "
        "host's adapter from Injector.I", (tester) async {
      // Given
      final stateAdapter = RecordingStateAdapter(
        AuthTestStateAdapters.riverpod,
      );
      storeSession(refreshTokenLifetime: const Duration(days: 30));
      // When
      final host = await AuthTestHost.start(
        tester,
        auth: auth,
        store: store,
        dataSource: ScriptedRemoteDataSource(),
        stateAdapter: stateAdapter,
      );
      await host.restart(tester);
      // Then
      expect(stateAdapter.initialValues.whereType<SessionState>(), [
        const Unauthenticated(),
      ]);
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
    });
  });
}
