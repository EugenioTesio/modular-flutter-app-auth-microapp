// Feature: Token model
import 'package:auth_microapp/auth_microapp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const signInJson = <String, Object?>{
    'access_token': 'at-secret',
    'expires_in': 900,
    'refresh_token': 'rt-secret',
    'refresh_expires_in': 2592000,
    'user': {'user_id': 'u-1', 'display_name': 'Ada'},
  };

  group('Given an OAuth 2.0 token response for a sign-in', () {
    test('When it is read, Then every field is kept', () {
      // Given
      // When
      final model = AuthTokenModel.fromJson(signInJson);
      // Then
      expect(model.accessToken, 'at-secret');
      expect(model.accessTokenLifetimeSeconds, 900);
      expect(model.refreshToken, 'rt-secret');
      expect(model.refreshTokenLifetimeSeconds, 2592000);
      expect(model.user?.userId, 'u-1');
      expect(model.user?.displayName, 'Ada');
      expect(model.user?.email, isNull);
    });

    test('When it goes to JSON and back, Then the JSON is the same', () {
      // Given
      final model = AuthTokenModel.fromJson(signInJson);
      // When
      final json = model.toJson();
      // Then
      expect(json, signInJson);
    });

    test('When it is printed, Then no token shows', () {
      // Given
      final model = AuthTokenModel.fromJson(signInJson);
      // When
      final text = model.toString();
      // Then
      expect(
        text,
        'AuthTokenModel(access: present, refresh: present, user: present)',
      );
    });
  });

  group('Given a token response for a renewal', () {
    test('When it has only an access token, '
        'Then the refresh token and the user are absent', () {
      // Given
      const json = {'access_token': 'at-2', 'expires_in': 60};
      // When
      final model = AuthTokenModel.fromJson(json);
      // Then
      expect(model.refreshToken, isNull);
      expect(model.refreshTokenLifetimeSeconds, isNull);
      expect(model.user, isNull);
      expect(model.toJson(), json);
    });
  });

  group('Given a token response that is wrong', () {
    final cases = <String, Map<String, Object?>>{
      'access_token is missing': {'expires_in': 60},
      'access_token is empty': {'access_token': '', 'expires_in': 60},
      'expires_in is missing': {'access_token': 'at-secret'},
      'expires_in is a string': {
        'access_token': 'at-secret',
        'expires_in': '60',
      },
      'refresh_token is empty': {
        'access_token': 'at-secret',
        'expires_in': 60,
        'refresh_token': '',
      },
      'refresh_expires_in is a string': {
        'access_token': 'at-secret',
        'expires_in': 60,
        'refresh_expires_in': 'soon',
      },
      'user is a string': {
        'access_token': 'at-secret',
        'expires_in': 60,
        'user': 'u-1',
      },
    };
    for (final MapEntry(key: name, value: json) in cases.entries) {
      test('When $name, '
          'Then a FormatException names the field and no token', () {
        // Given
        // When
        Object? thrown;
        try {
          AuthTokenModel.fromJson(json);
        } on FormatException catch (exception) {
          thrown = exception;
        }
        // Then
        final message = (thrown! as FormatException).message;
        expect(message, contains(name.split(' ').first));
        expect(message, isNot(contains('secret')));
      });
    }
  });
}
