// Feature: User model
import 'package:auth_microapp/auth_microapp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  const user = AuthUserModel(
    userId: 'u-1f6c0a2e',
    displayName: 'Ada Demo',
    email: 'ada@example.com',
  );

  group('Given a user model', () {
    test('When it goes to JSON and back, Then the same model comes back', () {
      // Given
      // When
      final json = user.toJson();
      final read = AuthUserModel.fromJson(json);
      // Then
      expect(json, {
        'user_id': 'u-1f6c0a2e',
        'display_name': 'Ada Demo',
        'email': 'ada@example.com',
      });
      expect(read, user);
    });

    test('When it has only an id, Then its JSON leaves the rest out', () {
      // Given
      const bare = AuthUserModel(userId: 'u-1');
      // When
      final json = bare.toJson();
      // Then
      expect(json, {'user_id': 'u-1'});
      expect(AuthUserModel.fromJson(json), bare);
    });

    test('When it becomes an entity and back, '
        'Then the identity matches, without a phone or custom properties', () {
      // Given
      const identity = UserIdentity(
        userId: 'u-1',
        displayName: 'Ada',
        email: 'ada@example.com',
        phoneNumber: '+1 555 0100',
        customProperties: {'segment': 'gold'},
      );
      // When
      final model = AuthUserModel.fromEntity(identity);
      final entity = model.toEntity();
      // Then
      expect(
        entity,
        const UserIdentity(
          userId: 'u-1',
          displayName: 'Ada',
          email: 'ada@example.com',
        ),
      );
      expect(model.toJson().keys, ['user_id', 'display_name', 'email']);
    });

    test('When it is printed, Then no id, name, or email shows', () {
      // Given
      // When
      final text = user.toString();
      // Then
      expect(
        text,
        'AuthUserModel(userId: present, displayName: present, '
        'email: present)',
      );
    });
  });

  group('Given JSON that is wrong', () {
    final cases = <String, Map<String, Object?>>{
      'user_id is missing': {'display_name': 'Ada'},
      'user_id is empty': {'user_id': ''},
      'user_id is a number': {'user_id': 7},
      'display_name is a number': {'user_id': 'u-1', 'display_name': 7},
      'email is a list': {
        'user_id': 'u-1',
        'email': ['ada@example.com'],
      },
    };
    for (final MapEntry(key: name, value: json) in cases.entries) {
      test('When $name, '
          'Then a FormatException names the field and no value', () {
        // Given
        // When
        Object? thrown;
        try {
          AuthUserModel.fromJson(json);
        } on FormatException catch (exception) {
          thrown = exception;
        }
        // Then
        final message = (thrown! as FormatException).message;
        expect(message, contains(name.split(' ').first));
        expect(message, isNot(contains('ada@example.com')));
        expect(message, isNot(contains('Ada')));
      });
    }
  });
}
