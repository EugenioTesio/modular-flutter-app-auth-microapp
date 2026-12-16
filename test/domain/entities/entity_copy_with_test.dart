// Feature: Entity copies
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/domain/entities/auth_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();

  group('Given credentials', () {
    const credentials = AuthCredentials(username: 'ada', password: 'secret');

    test('When copied with nothing, Then the copy equals the original', () {
      // Given
      // When
      final copy = credentials.copyWith();
      // Then
      expect(copy, credentials);
    });

    test('When copied with another password, '
        'Then only the password changes', () {
      // Given
      // When
      final copy = credentials.copyWith(password: 'other');
      // Then
      expect(copy, const AuthCredentials(username: 'ada', password: 'other'));
    });
  });

  group('Given tokens', () {
    test('When copied with nothing, Then the copy equals the original', () {
      // Given
      final tokens = AuthTestSessions.ada(now: clock.now()).tokens;
      // When
      final copy = tokens.copyWith();
      // Then
      expect(copy, tokens);
    });

    test('When copied with a new access token and expiry, '
        'Then the refresh token and its expiry are kept', () {
      // Given
      final tokens = AuthTestSessions.ada(now: clock.now()).tokens;
      final later = tokens.accessTokenExpiresAt.add(const Duration(hours: 1));
      // When
      final copy = tokens.copyWith(
        accessToken: 'test-at-new',
        accessTokenExpiresAt: later,
      );
      // Then
      expect(
        copy,
        AuthTokens(
          accessToken: 'test-at-new',
          accessTokenExpiresAt: later,
          refreshToken: tokens.refreshToken,
          refreshTokenExpiresAt: tokens.refreshTokenExpiresAt,
        ),
      );
    });
  });

  group('Given a session', () {
    test('When copied with another identity, Then the tokens are kept', () {
      // Given
      final session = AuthTestSessions.ada(now: clock.now());
      // When
      final copy = session.copyWith(identity: AuthTestSessions.graceIdentity);
      // Then
      expect(copy.tokens, session.tokens);
      expect(copy.identity, AuthTestSessions.graceIdentity);
      expect(copy, isNot(session));
    });
  });
}
