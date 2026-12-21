// Feature: End the session
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/domain/use_cases/end_session.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_state_adapters.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    late ControlledClock clock;
    late AuthTestStore store;
    late AuthSessionKeeper keeper;
    late AuthEndSessionUseCase endSession;
    late List<String> timeline;

    setUp(() {
      clock = ControlledClock();
      store = AuthTestStore();
      keeper = AuthSessionKeeper()
        ..createSessionState(AuthTestStateAdapters.riverpod)
        ..completeRestore(null);
      timeline = [];
      keeper.sessionState.listen((_, state) => timeline.add('publish $state'));
      keeper.events.listen((event) => timeline.add('event $event'));
      endSession = AuthEndSessionUseCase(
        keeper: keeper,
        repository: AuthSessionRepositoryImpl(
          dataSource: variant.create(now: clock.now),
          localStore: AuthSessionLocalStore(store: store),
          logger: CoreAppLogger(),
          crashReporter: CoreCrashReporter(),
          now: clock.now,
        ),
      );
    });

    for (final reason in AuthSessionEndReason.values) {
      group('Given a signed-in session, ended as ${reason.name}', () {
        test('When the session ends, '
            'Then the epoch rises before the delete, Unauthenticated is '
            'published after it, and the ended event is reported', () async {
          // Given
          final session = AuthTestSessions.ada(now: clock.now());
          keeper.begin(session);
          store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
            session,
          );
          await pumpEventQueue();
          timeline.clear();
          final epochBefore = keeper.epoch;
          int? epochAtDelete;
          final deleteStore = _ObservedStore(
            store,
            onDelete: () async {
              epochAtDelete = keeper.epoch;
              // Let any state published so far reach the timeline first.
              await pumpEventQueue();
              timeline.add('delete');
            },
          );
          endSession = AuthEndSessionUseCase(
            keeper: keeper,
            repository: AuthSessionRepositoryImpl(
              dataSource: variant.create(now: clock.now),
              localStore: AuthSessionLocalStore(store: deleteStore),
              logger: CoreAppLogger(),
              crashReporter: CoreCrashReporter(),
              now: clock.now,
            ),
          );
          // When
          final ended = await endSession(reason);
          await pumpEventQueue();
          // Then
          expect(ended, session);
          expect(epochAtDelete, epochBefore + 1);
          expect(keeper.epoch, epochBefore + 1);
          expect(store.values, isEmpty);
          expect(keeper.current, isNull);
          expect(timeline, [
            'delete',
            'publish Unauthenticated()',
            'event ${AuthSessionEndedEvent(reason)}',
          ]);
        });
      });
    }

    group('Given nobody signed in', () {
      test('When the session ends, '
          'Then nothing happens and null comes back', () async {
        // Given
        await pumpEventQueue();
        timeline.clear();
        // When
        final ended = await endSession(AuthSessionEndReason.signedOut);
        await pumpEventQueue();
        // Then
        expect(ended, isNull);
        expect(keeper.epoch, 0);
        expect(store.calls, isEmpty);
        expect(timeline, isEmpty);
      });
    });

    group('Given a signed-in session ended once', () {
      test('When it ends a second time, '
          'Then nothing more happens and null comes back', () async {
        // Given
        keeper.begin(AuthTestSessions.ada(now: clock.now()));
        await endSession(AuthSessionEndReason.signedOut);
        await pumpEventQueue();
        timeline.clear();
        store.calls.clear();
        // When
        final ended = await endSession(AuthSessionEndReason.signedOut);
        await pumpEventQueue();
        // Then
        expect(ended, isNull);
        expect(store.calls, isEmpty);
        expect(timeline, isEmpty);
      });
    });
  });
}

/// Store that awaits [onDelete] before each delete reaches [_inner].
final class _ObservedStore implements SecureKeyValueStore {
  _ObservedStore(this._inner, {required this.onDelete});

  final SecureKeyValueStore _inner;
  final Future<void> Function() onDelete;

  @override
  Future<Result<void, StorageException>> delete(String key) async {
    await onDelete();
    return _inner.delete(key);
  }

  @override
  Future<Result<bool, StorageException>> containsKey(String key) =>
      _inner.containsKey(key);

  @override
  Future<Result<String?, StorageException>> read(String key) =>
      _inner.read(key);

  @override
  Future<Result<void, StorageException>> write(String key, String value) =>
      _inner.write(key, value);
}
