// Feature: Demo remote data source
import 'package:auth_microapp/auth_microapp.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../../support/controlled_clock.dart';

void main() {
  late ControlledClock clock;
  late AuthDemoRemoteDataSource source;

  setUp(() {
    clock = ControlledClock();
    source = AuthDemoRemoteDataSource(
      delay: Duration.zero,
      accessTokenLifetime: const Duration(seconds: 60),
      refreshTokenLifetime: const Duration(minutes: 5),
      now: clock.now,
    );
  });

  Future<AuthTokenModel> signInAda() async {
    final result = await source.signIn(
      username: 'ada',
      password: 'demo-pass-1',
    );
    return (result as Ok<AuthTokenModel, AuthException>).value;
  }

  group('Given the demo accounts', () {
    test(
      'When Ada signs in with her password, '
      'Then both tokens, whole-second lifetimes, and her user come back',
      () async {
        // Given
        // When
        final tokenModel = await signInAda();
        // Then
        expect(
          tokenModel.accessToken,
          matches(RegExp(r'^demo-at-[A-Za-z0-9_-]{22}$')),
        );
        expect(
          tokenModel.refreshToken,
          matches(RegExp(r'^demo-rt-[A-Za-z0-9_-]{22}-[0-9a-z]+$')),
        );
        expect(tokenModel.accessTokenLifetimeSeconds, 60);
        expect(tokenModel.refreshTokenLifetimeSeconds, 300);
        expect(
          tokenModel.user,
          const AuthUserModel(
            userId: 'u-1f6c0a2e',
            displayName: 'Ada Demo',
            email: 'ada@example.com',
          ),
        );
      },
    );

    test('When Grace signs in with her password, '
        'Then her user comes back', () async {
      // Given
      // When
      final result = await source.signIn(
        username: 'grace',
        password: 'demo-pass-2',
      );
      // Then
      final tokenModel = (result as Ok<AuthTokenModel, AuthException>).value;
      expect(tokenModel.user?.userId, 'u-8b41d7c3');
    });

    test('When the tokens are read, '
        'Then they hold no user id, name, or email', () async {
      // Given
      // When
      final tokenModel = await signInAda();
      // Then
      for (final token in [tokenModel.accessToken, tokenModel.refreshToken!]) {
        for (final value in ['u-1f6c0a2e', 'ada', 'Ada', 'example.com']) {
          expect(token.contains(value), isFalse, reason: 'token holds $value');
        }
      }
    });

    final failures = <String, (String, String, AuthException)>{
      'a wrong password': (
        'ada',
        'wrong',
        const AuthException(type: AuthExceptionType.invalidCredentials),
      ),
      'an unknown username': (
        'nobody',
        'demo-pass-1',
        const AuthException(type: AuthExceptionType.invalidCredentials),
      ),
      'demo.locked': (
        'demo.locked',
        'x',
        const AuthException(type: AuthExceptionType.accountLocked),
      ),
      'demo.offline': (
        'demo.offline',
        'x',
        const AuthException(
          type: AuthExceptionType.unreachable,
          apiException: ApiException(type: ApiExceptionType.noConnectivity),
        ),
      ),
      'demo.error': (
        'demo.error',
        'x',
        const AuthException(
          type: AuthExceptionType.backendError,
          apiException: ApiException(
            type: ApiExceptionType.serverError,
            statusCode: 503,
          ),
        ),
      ),
    };
    for (final MapEntry(key: name, value: (username, password, expected))
        in failures.entries) {
      test(
        'When signing in with $name, Then ${expected.type.name} comes back',
        () async {
          // Given
          // When
          final result = await source.signIn(
            username: username,
            password: password,
          );
          // Then
          expect(result, Err<AuthTokenModel, AuthException>(expected));
        },
      );
    }

    test('When an outcome username comes with an empty password, '
        'Then invalidCredentials comes back', () async {
      // Given
      // When
      final result = await source.signIn(username: 'demo.locked', password: '');
      // Then
      expect(
        result,
        const Err<AuthTokenModel, AuthException>(
          AuthException(type: AuthExceptionType.invalidCredentials),
        ),
      );
    });
  });

  group('Given a signed-in refresh token', () {
    test(
      'When it is renewed by a new instance after a restart, '
      'Then new tokens with a full lifetime and no identity come back',
      () async {
        // Given
        final tokenModel = await signInAda();
        clock.advance(const Duration(minutes: 4));
        final restarted = AuthDemoRemoteDataSource(
          delay: Duration.zero,
          accessTokenLifetime: const Duration(seconds: 60),
          refreshTokenLifetime: const Duration(minutes: 5),
          now: clock.now,
        );
        // When
        final result = await restarted.renew(
          refreshToken: tokenModel.refreshToken!,
        );
        // Then
        final renewed = (result as Ok<AuthTokenModel, AuthException>).value;
        expect(renewed.accessToken, isNot(tokenModel.accessToken));
        expect(renewed.refreshToken, isNot(tokenModel.refreshToken));
        expect(renewed.refreshTokenLifetimeSeconds, 300);
        expect(renewed.user, isNull);
      },
    );

    test('When it is renewed twice, Then the second renewal is rejected '
        'because the token was retired', () async {
      // Given
      final tokenModel = await signInAda();
      await source.renew(refreshToken: tokenModel.refreshToken!);
      // When
      final second = await source.renew(refreshToken: tokenModel.refreshToken!);
      // Then
      expect(
        second,
        const Err<AuthTokenModel, AuthException>(
          AuthException(type: AuthExceptionType.tokenRejected),
        ),
      );
    });

    test('When it is renewed after its expiry, Then it is rejected', () async {
      // Given
      final tokenModel = await signInAda();
      clock.advance(const Duration(minutes: 5));
      // When
      final result = await source.renew(refreshToken: tokenModel.refreshToken!);
      // Then
      expect(
        result,
        const Err<AuthTokenModel, AuthException>(
          AuthException(type: AuthExceptionType.tokenRejected),
        ),
      );
    });

    test('When it is revoked and then renewed, '
        'Then the revocation succeeds and the renewal is rejected', () async {
      // Given
      final tokenModel = await signInAda();
      // When
      final revoked = await source.revoke(
        accessToken: tokenModel.accessToken,
        refreshToken: tokenModel.refreshToken!,
      );
      final result = await source.renew(refreshToken: tokenModel.refreshToken!);
      // Then
      expect(revoked, const Ok<void, AuthException>(null));
      expect(
        result,
        const Err<AuthTokenModel, AuthException>(
          AuthException(type: AuthExceptionType.tokenRejected),
        ),
      );
    });
  });

  group('Given a malformed refresh token', () {
    for (final token in [
      '',
      'not-a-demo-token',
      'demo-rt-short-1',
      'demo-rt-AAAAAAAAAAAAAAAAAAAAAA-',
      'demo-rt-AAAAAAAAAAAAAAAAAAAAAA-!!!',
      'demo-at-AAAAAAAAAAAAAAAAAAAAAA',
    ]) {
      test('When "$token" is renewed, Then it is rejected', () async {
        // Given
        // When
        final result = await source.renew(refreshToken: token);
        // Then
        expect(
          result,
          const Err<AuthTokenModel, AuthException>(
            AuthException(type: AuthExceptionType.tokenRejected),
          ),
        );
      });
    }
  });

  group('Given a delay of 600 milliseconds', () {
    test('When a sign-in is sent, '
        'Then it answers only after the delay', () {
      fakeAsync((async) {
        // Given
        final delayed = AuthDemoRemoteDataSource(now: clock.now);
        Result<AuthTokenModel, AuthException>? result;
        // When
        delayed
            .signIn(username: 'ada', password: 'demo-pass-1')
            .then((value) => result = value);
        async.elapse(const Duration(milliseconds: 599));
        final before = result;
        async.elapse(const Duration(milliseconds: 1));
        // Then
        expect(before, isNull);
        expect(result, isA<Ok<AuthTokenModel, AuthException>>());
      });
    });
  });

  group('Given a token model and an exception', () {
    test('When they are printed, Then no token shows', () async {
      // Given
      final tokenModel = await signInAda();
      const exception = AuthException(
        type: AuthExceptionType.unreachable,
        apiException: ApiException(type: ApiExceptionType.noConnectivity),
      );
      // When
      final tokenModelText = tokenModel.toString();
      final exceptionText = exception.toString();
      // Then
      expect(
        tokenModelText,
        'AuthTokenModel(access: present, refresh: present, user: present)',
      );
      expect(exceptionText, 'AuthException(unreachable, api: noConnectivity)');
    });
  });
}
