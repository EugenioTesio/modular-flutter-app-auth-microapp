// Feature: Expiries count from the answer's arrival
import 'dart:convert';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/models/auth_stored_session_model.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:auth_microapp/src/domain/mappers/auth_stored_session_mapper.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';
import '../../support/scripted_remote_data_source.dart';

void main() {
  group('Given an answer with lifetimes of 90 s and 600 s that arrives 5 s '
      'after the request', () {
    const tokenModel = AuthTokenModel(
      accessToken: 'at-1',
      accessTokenLifetimeSeconds: 90,
      refreshToken: 'rt-1',
      refreshTokenLifetimeSeconds: 600,
      user: ScriptedRemoteDataSource.defaultUser,
    );
    late ControlledClock clock;
    late DateTime requestedAt;
    late AuthTestStore store;
    late ScriptedRemoteDataSource source;
    late AuthSessionRepositoryImpl repository;

    setUp(() {
      clock = ControlledClock();
      requestedAt = clock.now();
      store = AuthTestStore();
      source = ScriptedRemoteDataSource();
      repository = AuthSessionRepositoryImpl(
        dataSource: source,
        localStore: AuthSessionLocalStore(store: store),
        logger: CoreAppLogger(),
        crashReporter: CoreCrashReporter(),
        now: clock.now,
      );
    });

    Future<void> expectStoredFromArrival(
      Result<AuthSession, AuthException> answer,
    ) async {
      await repository.save((answer as Ok<AuthSession, AuthException>).value);
      final json = jsonDecode(store.values[AuthSessionLocalStore.key]!);
      final stored = AuthStoredSessionMapper.toEntity(
        AuthStoredSessionModel.fromJson(json as Map<String, Object?>),
      );
      expect(
        stored.tokens.accessTokenExpiresAt,
        requestedAt.add(const Duration(seconds: 95)),
      );
      expect(
        stored.tokens.refreshTokenExpiresAt,
        requestedAt.add(const Duration(seconds: 605)),
      );
    }

    test(
      'When a sign-in gets it, '
      'Then the stored expiries are the arrival plus each lifetime',
      () async {
        // Given
        final answer = source.answerSignInLater();
        final pending = repository.signIn(
          const AuthCredentials(username: 'tester', password: 'secret'),
        );
        clock.advance(const Duration(seconds: 5));
        // When
        answer.complete(const Ok(tokenModel));
        final result = await pending;
        // Then
        await expectStoredFromArrival(result);
      },
    );

    test(
      'When a renewal gets it, '
      'Then the stored expiries are the arrival plus each lifetime',
      () async {
        // Given
        final answer = source.answerRenewLater();
        final pending = repository.renew(
          AuthTestSessions.ada(now: requestedAt),
        );
        clock.advance(const Duration(seconds: 5));
        // When
        answer.complete(const Ok(tokenModel));
        final result = await pending;
        // Then
        await expectStoredFromArrival(result);
      },
    );
  });
}
