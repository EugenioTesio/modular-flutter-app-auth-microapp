// Feature: Stored session model
import 'package:auth_microapp/src/data/models/auth_stored_session_model.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();

  Map<String, Object?> validJson() =>
      AuthStoredSessionModel.fromEntity(AuthTestSessions.ada(now: clock.now()))
          .toJson();

  group('Given a session entity', () {
    test('When it becomes a model, goes to JSON and back, and becomes an '
        'entity again, Then the same session comes back with UTC expiries', () {
      // Given
      final session = AuthTestSessions.ada(now: clock.now());
      // When
      final json = AuthStoredSessionModel.fromEntity(session).toJson();
      final restored = AuthStoredSessionModel.fromJson(json).toEntity();
      // Then
      expect(restored, session);
      expect(restored.tokens.accessTokenExpiresAt.isUtc, isTrue);
      expect(restored.tokens.refreshTokenExpiresAt.isUtc, isTrue);
      expect(json['version'], 1);
    });

    test('When its identity has a phone number and custom properties, '
        'Then neither is written', () {
      // Given
      final session = AuthSession(
        tokens: AuthTestSessions.ada(now: clock.now()).tokens,
        identity: const UserIdentity(
          userId: 'u-1',
          phoneNumber: '+1 555 0100',
          customProperties: {'segment': 'gold'},
        ),
      );
      // When
      final json = AuthStoredSessionModel.fromEntity(session).toJson();
      // Then
      expect(json['user'], {'user_id': 'u-1'});
    });

    test('When the model is printed, Then no token or user shows', () {
      // Given
      final model = AuthStoredSessionModel.fromEntity(
        AuthTestSessions.ada(now: clock.now()),
      );
      // When
      final text = model.toString();
      // Then
      expect(text, 'AuthStoredSessionModel(tokens: present, user: present)');
    });
  });

  group('Given stored JSON that is wrong', () {
    final cases = <String, void Function(Map<String, Object?> json)>{
      'access_token is missing': (json) => json.remove('access_token'),
      'refresh_token is empty': (json) => json['refresh_token'] = '',
      'access_token_expires_at is not an instant': (json) =>
          json['access_token_expires_at'] = 'tomorrow',
      'refresh_token_expires_at is missing': (json) =>
          json.remove('refresh_token_expires_at'),
      'user is missing': (json) => json.remove('user'),
      'user_id is missing': (json) => json['user'] = {'display_name': 'Ada'},
      'display_name is a number': (json) =>
          json['user'] = {'user_id': 'u-1', 'display_name': 7},
    };
    for (final MapEntry(key: name, value: change) in cases.entries) {
      test('When $name, '
          'Then a FormatException names the field and no value', () {
        // Given
        final json = validJson();
        change(json);
        // When
        Object? thrown;
        try {
          AuthStoredSessionModel.fromJson(json);
        } on FormatException catch (exception) {
          thrown = exception;
        }
        // Then
        final message = (thrown! as FormatException).message;
        expect(message, contains(name.split(' ').first));
        expect(
          message,
          isNot(contains(json['access_token']?.toString() ?? '?')),
        );
      });
    }
  });
}
