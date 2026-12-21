// Feature: Sign in with a username and a password
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/domain/use_cases/sign_in.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_state_adapters.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/data_source_variants.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    group('Given the sign-in use case', () {
      late ControlledClock clock;
      late AuthTestStore store;
      late ScriptedRemoteDataSource source;
      late AuthSessionKeeper keeper;
      late List<CoreLogEntry> entries;
      late List<CoreCrashReport> reports;
      late List<AuthSessionEvent> events;
      late AuthSignInUseCase signIn;

      setUp(() {
        clock = ControlledClock();
        store = AuthTestStore();
        source = variant.create(now: clock.now);
        keeper = AuthSessionKeeper()
          ..createSessionState(AuthTestStateAdapters.riverpod)
          ..completeRestore(null);
        entries = [];
        reports = [];
        events = [];
        keeper.events.listen(events.add);
        final logger = CoreAppLogger()..entries.listen(entries.add);
        final crashReporter = CoreCrashReporter()..reports.listen(reports.add);
        signIn = AuthSignInUseCase(
          keeper: keeper,
          repository: AuthSessionRepositoryImpl(
            dataSource: source,
            localStore: AuthSessionLocalStore(store: store),
            logger: logger,
            crashReporter: crashReporter,
            now: clock.now,
          ),
        );
      });

      test('When the user signs in with valid credentials, '
          'Then the session is stored first, then Authenticated is '
          'published with the identity', () async {
        // Given
        bool? storedWhenPublished;
        keeper.sessionState.listen(
          (_, _) => storedWhenPublished = store.values.containsKey(
            AuthSessionLocalStore.key,
          ),
        );
        // When
        final result = await signIn(variant.validCredentials);
        await pumpEventQueue();
        // Then
        expect(result, isA<Ok<void, AuthException>>());
        expect(storedWhenPublished, isTrue);
        expect(keeper.sessionState.value, Authenticated(variant.identity));
        expect(events, [const AuthSignedInEvent()]);
      });

      for (final type in AuthExceptionType.values) {
        test('When the backend answers ${type.name}, '
            'Then the use case returns it, reports it, and the user stays '
            'signed out with nothing stored', () async {
          // Given
          final credentials = variant.credentialsAnswering(source, type);
          // When
          final result = await signIn(credentials);
          await pumpEventQueue();
          // Then
          expect(
            result,
            isA<Err<void, AuthException>>().having(
              (err) => err.exception.type,
              'type',
              type,
            ),
          );
          expect(keeper.sessionState.value, const Unauthenticated());
          expect(events, [AuthSignInExceptionEvent(type)]);
          expect(store.calls, isNot(contains('write auth.session')));
        });
      }

      test('When the session can\'t be stored, '
          'Then the user is still signed in for this run, with a warning and '
          'a handled error', () async {
        // Given
        store.failWritesWith = StorageExceptionType.unavailable;
        // When
        final result = await signIn(variant.validCredentials);
        await pumpEventQueue();
        // Then
        expect(result, isA<Ok<void, AuthException>>());
        expect(keeper.sessionState.value, Authenticated(variant.identity));
        expect(entries.single.message, 'Session not stored');
        expect(reports.single.reason, 'auth session not stored');
      });
    });
  });
}
