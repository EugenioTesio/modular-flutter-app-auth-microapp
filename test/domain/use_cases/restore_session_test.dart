// Feature: Restore the session at startup
import 'dart:convert';

import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/use_cases/restore_session.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_state_adapters.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/data_source_variants.dart';
import '../../support/recorded_output.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    group('Given a stored value at startup', () {
      late ControlledClock clock;
      late AuthTestStore store;
      late ScriptedRemoteDataSource source;
      late AuthSessionKeeper keeper;
      late List<CoreLogEntry> entries;
      late AuthRestoreSessionUseCase restore;

      setUp(() {
        clock = ControlledClock();
        store = AuthTestStore();
        source = variant.create(now: clock.now);
        keeper = AuthSessionKeeper()
          ..createSessionState(AuthTestStateAdapters.riverpod);
        entries = [];
        final logger = CoreAppLogger()..entries.listen(entries.add);
        restore = AuthRestoreSessionUseCase(
          keeper: keeper,
          repository: AuthSessionRepositoryImpl(
            dataSource: source,
            localStore: AuthSessionLocalStore(store: store),
            logger: logger,
            crashReporter: CoreCrashReporter(),
            now: clock.now,
          ),
        );
      });

      void expectNoNetwork() {
        expect(source.signInCalls, isEmpty);
        expect(source.renewCalls, isEmpty);
        expect(source.revokeCalls, isEmpty);
      }

      test(
        'When a valid session is restored, '
        'Then the user is Authenticated, with one read and no network call',
        () async {
          // Given
          final session = AuthTestSessions.ada(now: clock.now());
          store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
            session,
          );
          clock.advance(const Duration(days: 1));
          // When
          await restore();
          // Then
          expect(keeper.isRestored, isTrue);
          expect(keeper.current, session);
          expect(
            keeper.sessionState.value,
            const Authenticated(AuthTestSessions.adaIdentity),
          );
          expect(store.calls, ['read ${AuthSessionLocalStore.key}']);
          expectNoNetwork();
        },
      );

      test(
        'When the refresh token has expired, '
        'Then the user starts signed out and the stored value is deleted',
        () async {
          // Given
          store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
            AuthTestSessions.ada(
              now: clock.now(),
              refreshTokenLifetime: const Duration(minutes: 5),
            ),
          );
          clock.advance(const Duration(minutes: 5));
          // When
          await restore();
          // Then
          expect(keeper.current, isNull);
          expect(keeper.sessionState.value, const Unauthenticated());
          expect(store.values, isEmpty);
          expect(entries.single.message, 'Stored session discarded');
          expect(entries.single.context, {'cause': 'expired'});
          expectNoNetwork();
        },
      );

      for (final (cause, value) in [
        ('unreadable', 'not json at all'),
        ('unreadable', '[1, 2, 3]'),
        ('unknownFormat', jsonEncode({'version': 99})),
        ('incomplete', jsonEncode({'version': 1, 'access_token': 'at'})),
      ]) {
        test('When the stored value is $cause ($value), '
            'Then it is deleted, with a warning that names the cause and no '
            'value', () async {
          // Given
          store.values[AuthSessionLocalStore.key] = value;
          // When
          await restore();
          // Then
          expect(keeper.sessionState.value, const Unauthenticated());
          expect(store.values, isEmpty);
          expect(store.calls, [
            'read ${AuthSessionLocalStore.key}',
            'delete ${AuthSessionLocalStore.key}',
          ]);
          expect(entries.single.message, 'Stored session discarded');
          expect(entries.single.context, {'cause': cause});
          expect(RecordedOutput.textOf(entries), isNot(contains(value)));
          expectNoNetwork();
        });
      }

      test(
        'When the store can\'t be read, '
        'Then the user starts signed out with an unreadable warning',
        () async {
          // Given
          store.failReadsWith = StorageExceptionType.unavailable;
          // When
          await restore();
          // Then
          expect(keeper.isRestored, isTrue);
          expect(keeper.sessionState.value, const Unauthenticated());
          expect(entries.single.context, {'cause': 'unreadable'});
        },
      );

      test(
        'When the refresh token was renewed, '
        'Then the session restores after the first lifetime has passed',
        () async {
          // Given
          final first = AuthTestSessions.ada(
            now: clock.now(),
            refreshTokenLifetime: const Duration(minutes: 5),
          );
          clock.advance(const Duration(minutes: 4));
          final renewed = first.copyWith(
            tokens: first.tokens.copyWith(
              refreshToken: 'test-rt-ada-2',
              refreshTokenExpiresAt: clock.now().add(
                const Duration(minutes: 5),
              ),
            ),
          );
          store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
            renewed,
          );
          clock.advance(const Duration(minutes: 3));
          // When
          await restore();
          // Then
          expect(keeper.current, renewed);
          expect(
            keeper.sessionState.value,
            const Authenticated(AuthTestSessions.adaIdentity),
          );
          expectNoNetwork();
        },
      );

      test('When nothing is stored, '
          'Then the user starts signed out with no warning', () async {
        // Given
        // When
        await restore();
        // Then
        expect(keeper.isRestored, isTrue);
        expect(keeper.sessionState.value, const Unauthenticated());
        expect(entries, isEmpty);
        expect(store.calls, ['read ${AuthSessionLocalStore.key}']);
      });
    });
  });
}
