// Feature: No secret in a printed value
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/models/auth_stored_session_model.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:auth_microapp/src/domain/entities/auth_tokens.dart';
import 'package:auth_microapp/src/exceptions/auth_stored_session_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  const accessToken = 'secret-access';
  const refreshToken = 'secret-refresh';
  const username = 'secret-username';
  const password = 'secret-password';
  const user = AuthUserModel(
    userId: 'secret-id',
    displayName: 'secret-name',
    email: 'secret-email',
  );
  final expiry = DateTime.utc(2031, 5, 17);
  final tokens = AuthTokens(
    accessToken: accessToken,
    accessTokenExpiresAt: expiry,
    refreshToken: refreshToken,
    refreshTokenExpiresAt: expiry,
  );

  group('Given a value that holds secrets or personal data', () {
    for (final (value, expected) in <(Object, String)>[
      (
        const AuthTokenModel(
          accessToken: accessToken,
          accessTokenLifetimeSeconds: 60,
          refreshToken: refreshToken,
          refreshTokenLifetimeSeconds: 300,
          user: user,
        ),
        'AuthTokenModel(access: present, refresh: present, user: present)',
      ),
      (
        const AuthTokenModel(
          accessToken: accessToken,
          accessTokenLifetimeSeconds: 60,
        ),
        'AuthTokenModel(access: present, refresh: absent, user: absent)',
      ),
      (
        user,
        'AuthUserModel(userId: present, displayName: present, '
            'email: present)',
      ),
      (
        AuthStoredSessionModel(
          accessToken: accessToken,
          accessTokenExpiresAt: expiry,
          refreshToken: refreshToken,
          refreshTokenExpiresAt: expiry,
          user: user,
        ),
        'AuthStoredSessionModel(tokens: present, user: present)',
      ),
      (tokens, 'AuthTokens(access: present, refresh: present)'),
      (
        AuthSession(
          tokens: tokens,
          identity: const UserIdentity(
            userId: 'secret-id',
            displayName: 'secret-name',
            email: 'secret-email',
          ),
        ),
        'AuthSession(tokens: present, identity: present)',
      ),
      (
        const AuthCredentials(username: username, password: password),
        'AuthCredentials(username: present, password: present)',
      ),
    ]) {
      test('When a ${value.runtimeType} is printed as $expected, '
          'Then it shows only what is present', () {
        // Given
        // When
        final text = '$value';
        // Then
        expect(text, expected);
        expect(text, isNot(contains('secret')));
        expect(text, isNot(contains('2031')));
      });
    }
  });

  group('Given an exception of the auth micro app', () {
    for (final type in AuthExceptionType.values) {
      test('When an AuthException of type ${type.name} is printed, '
          'Then it shows only its type', () {
        // Given
        final exception = AuthException(type: type);
        // When
        final text = '$exception';
        // Then
        expect(text, 'AuthException(${type.name})');
      });
    }

    test('When an AuthException that carries an API exception is printed, '
        "Then it shows the API exception's type, not its body", () {
      // Given
      const exception = AuthException(
        type: AuthExceptionType.backendError,
        apiException: ApiException(
          type: ApiExceptionType.serverError,
          statusCode: 503,
          body: 'secret-body',
        ),
      );
      // When
      final text = '$exception';
      // Then
      expect(text, 'AuthException(backendError, api: serverError)');
    });

    for (final type in AuthStoredSessionExceptionType.values) {
      test('When an AuthStoredSessionException of type ${type.name} is '
          'printed, Then it shows only its type', () {
        // Given
        final exception = AuthStoredSessionException(type);
        // When
        final text = '$exception';
        // Then
        expect(text, 'AuthStoredSessionException(${type.name})');
      });
    }
  });
}
