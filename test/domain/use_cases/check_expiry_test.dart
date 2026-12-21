// Feature: End the session when the refresh token has expired
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/domain/use_cases/check_expiry.dart';
import 'package:auth_microapp/src/domain/use_cases/end_session.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_state_adapters.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/data_source_variants.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late ControlledClock clock;
    late AuthTestStore store;
    late ScriptedRemoteDataSource source;
    late AuthSessionKeeper keeper;
    late List<String> timeline;
    late AuthCheckExpiryUseCase checkExpiry;

    setUp(() {
      clock = ControlledClock();
      store = AuthTestStore();
      source = variant.create(now: clock.now);
      keeper = AuthSessionKeeper()
        ..createSessionState(AuthTestStateAdapters.riverpod);
      timeline = [];
      final repository = AuthSessionRepositoryImpl(
        dataSource: source,
        localStore: AuthSessionLocalStore(store: store),
        logger: CoreAppLogger(),
        crashReporter: CoreCrashReporter(),
        now: clock.now,
      );
      checkExpiry = AuthCheckExpiryUseCase(
        keeper: keeper,
        endSession: AuthEndSessionUseCase(
          keeper: keeper,
          repository: repository,
        ),
        now: clock.now,
      );
    });

    void signIn({Duration refreshTokenLifetime = const Duration(minutes: 5)}) {
      final session = AuthTestSessions.ada(
        now: clock.now(),
        refreshTokenLifetime: refreshTokenLifetime,
      );
      keeper.completeRestore(session);
      store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
        session,
      );
    }

    Future<void> watch() async {
      await pumpEventQueue();
      keeper.sessionState.listen((_, state) => timeline.add('publish $state'));
      keeper.events.listen((event) => timeline.add('event $event'));
      store.calls.clear();
    }

    group('Given a signed-in session', () {
      test('When the refresh token has expired, '
          'Then the stored session is deleted, then Unauthenticated is '
          'published, with no renewal', () async {
        // Given
        signIn();
        await watch();
        clock.advance(const Duration(minutes: 6));
        // When
        await checkExpiry();
        await pumpEventQueue();
        // Then
        expect(store.calls, ['delete ${AuthSessionLocalStore.key}']);
        expect(store.values, isEmpty);
        expect(keeper.current, isNull);
        expect(timeline, [
          'publish ${const Unauthenticated()}',
          'event ${const AuthSessionEndedEvent(AuthSessionEndReason.expired)}',
        ]);
        expect(source.renewCalls, isEmpty);
      });

      test('When the refresh token is still valid, even after a long time '
          'in the background, '
          'Then nothing changes and nothing is published', () async {
        // Given
        signIn(refreshTokenLifetime: const Duration(days: 30));
        await watch();
        clock.advance(const Duration(days: 29));
        // When
        await checkExpiry();
        await pumpEventQueue();
        // Then
        expect(keeper.current, isNotNull);
        expect(store.calls, isEmpty);
        expect(timeline, isEmpty);
        expect(source.renewCalls, isEmpty);
      });
    });

    group('Given the user is signed out', () {
      test('When the check runs, '
          'Then nothing changes and nothing is published', () async {
        // Given
        keeper.completeRestore(null);
        await watch();
        // When
        await checkExpiry();
        await pumpEventQueue();
        // Then
        expect(store.calls, isEmpty);
        expect(timeline, isEmpty);
      });
    });

    group('Given the restore has not finished', () {
      test('When the check runs, '
          'Then it waits, and checks the restored session', () async {
        // Given
        var done = false;
        // When
        final check = checkExpiry().then((_) => done = true);
        await pumpEventQueue();
        // Then
        expect(done, isFalse);
        // When
        signIn();
        clock.advance(const Duration(minutes: 6));
        await check;
        // Then
        expect(done, isTrue);
        expect(keeper.current, isNull);
        expect(keeper.sessionState.value, const Unauthenticated());
        expect(store.values, isEmpty);
      });
    });
  });
}
