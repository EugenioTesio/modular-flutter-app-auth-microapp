// Feature: Session repository
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  late ControlledClock clock;
  late AuthTestStore store;
  late ScriptedRemoteDataSource source;
  late CoreAppLogger logger;
  late CoreCrashReporter crashReporter;
  late List<CoreLogEntry> entries;
  late List<CoreCrashReport> reports;
  late AuthSessionRepositoryImpl repository;

  const credentials = AuthCredentials(username: 'ada', password: 'demo-pass-1');
  const backendError = Err<AuthSession, AuthException>(
    AuthException(type: AuthExceptionType.backendError),
  );

  setUp(() {
    clock = ControlledClock();
    store = AuthTestStore();
    source = ScriptedRemoteDataSource();
    logger = CoreAppLogger();
    crashReporter = CoreCrashReporter();
    entries = [];
    reports = [];
    logger.entries.listen(entries.add);
    crashReporter.reports.listen(reports.add);
    repository = AuthSessionRepositoryImpl(
      dataSource: source,
      localStore: AuthSessionLocalStore(store: store),
      logger: logger,
      crashReporter: crashReporter,
      now: clock.now,
    );
  });

  tearDown(() async {
    await logger.dispose();
    await crashReporter.dispose();
  });

  group('Given a sign-in', () {
    test(
      'When the data source answers with a token model, '
      'Then the expiries are computed from the lifetimes on arrival',
      () async {
        // Given
        final completer = source.answerSignInLater();
        final pending = repository.signIn(credentials);
        clock.advance(const Duration(seconds: 10));
        // When
        completer.complete(
          const Ok(ScriptedRemoteDataSource.defaultSignInTokenModel),
        );
        final result = await pending;
        // Then
        final session = (result as Ok<AuthSession, AuthException>).value;
        final arrival = clock.now();
        expect(
          session.tokens.accessTokenExpiresAt,
          arrival.add(const Duration(seconds: 900)),
        );
        expect(
          session.tokens.refreshTokenExpiresAt,
          arrival.add(const Duration(seconds: 3600)),
        );
        expect(session.identity, ScriptedRemoteDataSource.defaultIdentity);
        expect(source.signInCalls, [credentials]);
        expect(store.calls, isEmpty);
      },
    );

    test('When the data source answers with an exception, '
        'Then the same exception comes back', () async {
      // Given
      const exception = AuthException(type: AuthExceptionType.accountLocked);
      source.answerSignIn(const Err(exception));
      // When
      final result = await repository.signIn(credentials);
      // Then
      expect(result, const Err<AuthSession, AuthException>(exception));
    });

    test('When the data source throws, Then backendError comes back', () async {
      // Given
      source.throwOnSignIn(StateError('boom'));
      // When
      final result = await repository.signIn(credentials);
      // Then
      expect(result, backendError);
    });

    final invalidTokenModels = {
      'no refresh token': const AuthTokenModel(
        accessToken: 'at',
        accessTokenLifetimeSeconds: 60,
        user: ScriptedRemoteDataSource.defaultUser,
      ),
      'no user': const AuthTokenModel(
        accessToken: 'at',
        accessTokenLifetimeSeconds: 60,
        refreshToken: 'rt',
        refreshTokenLifetimeSeconds: 60,
      ),
      'a lifetime of 0': const AuthTokenModel(
        accessToken: 'at',
        accessTokenLifetimeSeconds: 0,
        refreshToken: 'rt',
        refreshTokenLifetimeSeconds: 60,
        user: ScriptedRemoteDataSource.defaultUser,
      ),
      'a negative refresh lifetime': const AuthTokenModel(
        accessToken: 'at',
        accessTokenLifetimeSeconds: 60,
        refreshToken: 'rt',
        refreshTokenLifetimeSeconds: -1,
        user: ScriptedRemoteDataSource.defaultUser,
      ),
    };
    for (final MapEntry(key: name, value: tokenModel)
        in invalidTokenModels.entries) {
      test(
        'When the token model has $name, Then backendError comes back',
        () async {
          // Given
          source.answerSignIn(Ok(tokenModel));
          // When
          final result = await repository.signIn(credentials);
          // Then
          expect(result, backendError);
        },
      );
    }
  });

  group('Given a session to renew', () {
    test(
      'When the answer brings no refresh token and no identity, '
      'Then the refresh token, its expiry, and the identity are kept',
      () async {
        // Given
        final current = AuthTestSessions.ada(now: clock.now());
        clock.advance(const Duration(minutes: 1));
        source.answerRenew(
          const Ok(
            AuthTokenModel(accessToken: 'at-2', accessTokenLifetimeSeconds: 60),
          ),
        );
        // When
        final result = await repository.renew(current);
        // Then
        final renewed = (result as Ok<AuthSession, AuthException>).value;
        expect(renewed.tokens.accessToken, 'at-2');
        expect(
          renewed.tokens.accessTokenExpiresAt,
          clock.now().add(const Duration(seconds: 60)),
        );
        expect(renewed.tokens.refreshToken, current.tokens.refreshToken);
        expect(
          renewed.tokens.refreshTokenExpiresAt,
          current.tokens.refreshTokenExpiresAt,
        );
        expect(renewed.identity, current.identity);
        expect(source.renewCalls, [current.tokens.refreshToken]);
      },
    );

    test('When the answer rotates the refresh token, '
        'Then the new one gets its full lifetime from arrival', () async {
      // Given
      final current = AuthTestSessions.ada(now: clock.now());
      clock.advance(const Duration(minutes: 1));
      // When
      final result = await repository.renew(current);
      // Then
      final renewed = (result as Ok<AuthSession, AuthException>).value;
      expect(renewed.tokens.refreshToken, 'scripted-rt-2');
      expect(
        renewed.tokens.refreshTokenExpiresAt,
        clock.now().add(const Duration(seconds: 3600)),
      );
    });

    test('When the answer has a refresh token without a lifetime, '
        'Then backendError comes back', () async {
      // Given
      source.answerRenew(
        const Ok(
          AuthTokenModel(
            accessToken: 'at-2',
            accessTokenLifetimeSeconds: 60,
            refreshToken: 'rt-2',
          ),
        ),
      );
      // When
      final result = await repository.renew(
        AuthTestSessions.ada(now: clock.now()),
      );
      // Then
      expect(result, backendError);
    });

    test('When the data source throws, Then backendError comes back', () async {
      // Given
      source.throwOnRenew(StateError('boom'));
      // When
      final result = await repository.renew(
        AuthTestSessions.ada(now: clock.now()),
      );
      // Then
      expect(result, backendError);
    });
  });

  group('Given a stored session', () {
    test(
      'When it is valid, Then restore returns it and logs nothing',
      () async {
        // Given
        final session = AuthTestSessions.ada(now: clock.now());
        store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
          session,
        );
        // When
        final restored = await repository.restore();
        await pumpEventQueue();
        // Then
        expect(restored, session);
        expect(entries, isEmpty);
      },
    );

    test('When nothing is stored, Then restore returns null quietly', () async {
      // Given
      // When
      final restored = await repository.restore();
      await pumpEventQueue();
      // Then
      expect(restored, isNull);
      expect(entries, isEmpty);
      expect(store.calls, ['read auth.session']);
    });

    final discarded = <String, void Function()>{
      'unreadable': () => store.values[AuthSessionLocalStore.key] = '{oops',
      'incomplete': () =>
          store.values[AuthSessionLocalStore.key] = '{"version":1}',
      'unknownFormat': () =>
          store.values[AuthSessionLocalStore.key] = '{"version":2}',
      'expired': () {
        store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(
          AuthTestSessions.ada(
            now: clock.now(),
            refreshTokenLifetime: const Duration(minutes: 5),
          ),
        );
        clock.advance(const Duration(minutes: 5));
      },
    };
    for (final MapEntry(key: cause, value: arrange) in discarded.entries) {
      test('When it is $cause, '
          'Then it is deleted with a warning naming the cause', () async {
        // Given
        arrange();
        // When
        final restored = await repository.restore();
        await pumpEventQueue();
        // Then
        expect(restored, isNull);
        expect(store.values, isEmpty);
        expect(store.calls.last, 'delete auth.session');
        expect(entries, hasLength(1));
        expect(entries.single.level, LogLevel.warning);
        expect(entries.single.message, 'Stored session discarded');
        expect(entries.single.context, {'cause': cause});
      });
    }

    test('When the store cannot be read, '
        'Then it counts as unreadable and is deleted', () async {
      // Given
      store.failReadsWith = StorageExceptionType.unavailable;
      // When
      final restored = await repository.restore();
      await pumpEventQueue();
      // Then
      expect(restored, isNull);
      expect(store.calls, ['read auth.session', 'delete auth.session']);
      expect(entries.single.context, {'cause': 'unreadable'});
    });
  });

  group('Given a store that fails', () {
    test('When a session is saved and the write fails, '
        'Then a warning and a handled error name the cause', () async {
      // Given
      store.failWritesWith = StorageExceptionType.unwritable;
      // When
      await repository.save(AuthTestSessions.ada(now: clock.now()));
      await pumpEventQueue();
      // Then
      expect(entries.single.level, LogLevel.warning);
      expect(entries.single.message, 'Session not stored');
      expect(entries.single.context, {'cause': 'unwritable'});
      expect(reports.single.reason, 'auth session not stored');
      expect(reports.single.error, isA<StorageException>());
    });

    test('When the session is deleted and the delete fails, '
        'Then a warning names the cause', () async {
      // Given
      store.failDeletesWith = StorageExceptionType.undeletable;
      // When
      await repository.delete();
      await pumpEventQueue();
      // Then
      expect(entries.single.message, 'Session not deleted');
      expect(entries.single.context, {'cause': 'undeletable'});
    });
  });

  group('Given tokens to revoke', () {
    test('When the revocation succeeds, Then nothing is logged', () async {
      // Given
      final tokens = AuthTestSessions.ada(now: clock.now()).tokens;
      // When
      await repository.revoke(tokens);
      await pumpEventQueue();
      // Then
      expect(source.revokeCalls, [
        (accessToken: tokens.accessToken, refreshToken: tokens.refreshToken),
      ]);
      expect(entries, isEmpty);
    });

    test('When the revocation fails, Then a warning names its type', () async {
      // Given
      source.answerRevoke(
        const Err(AuthException(type: AuthExceptionType.unreachable)),
      );
      // When
      await repository.revoke(AuthTestSessions.ada(now: clock.now()).tokens);
      await pumpEventQueue();
      // Then
      expect(entries.single.message, 'Revocation failed');
      expect(entries.single.context, {'cause': 'unreachable'});
    });

    test('When the data source throws, '
        'Then a warning names backendError', () async {
      // Given
      source.throwOnRevoke(StateError('boom'));
      // When
      await repository.revoke(AuthTestSessions.ada(now: clock.now()).tokens);
      await pumpEventQueue();
      // Then
      expect(entries.single.context, {'cause': 'backendError'});
    });
  });

  group('Given every output of the repository', () {
    test('When every path has run, '
        'Then no log entry or report holds a token or a password', () async {
      // Given
      store.failWritesWith = StorageExceptionType.unwritable;
      store.failDeletesWith = StorageExceptionType.undeletable;
      source.answerRevoke(
        const Err(AuthException(type: AuthExceptionType.backendError)),
      );
      final session = AuthTestSessions.ada(now: clock.now());
      // When
      await repository.signIn(credentials);
      await repository.save(session);
      await repository.delete();
      await repository.revoke(session.tokens);
      await pumpEventQueue();
      // Then
      final outputs = [
        for (final entry in entries) '${entry.message} ${entry.context}',
        for (final report in reports) '${report.error} ${report.reason}',
      ].join('\n');
      for (final secret in [
        'demo-pass-1',
        session.tokens.accessToken,
        session.tokens.refreshToken,
        'scripted-at-1',
        'scripted-rt-1',
      ]) {
        expect(outputs, isNot(contains(secret)));
      }
    });
  });
}
