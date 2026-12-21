// Feature: User mapper
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/mappers/auth_user_mapper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

void main() {
  group('Given a user model', () {
    test('When it becomes an entity, Then every field is kept', () {
      // Given
      const model = AuthUserModel(
        userId: 'u-1',
        displayName: 'Ada',
        email: 'ada@example.com',
      );
      // When
      final identity = AuthUserMapper.toEntity(model);
      // Then
      expect(
        identity,
        const UserIdentity(
          userId: 'u-1',
          displayName: 'Ada',
          email: 'ada@example.com',
        ),
      );
    });
  });

  group('Given an identity with a phone number and custom properties', () {
    test('When it becomes a model and back, '
        'Then only the id, the name, and the email are kept', () {
      // Given
      const identity = UserIdentity(
        userId: 'u-1',
        displayName: 'Ada',
        email: 'ada@example.com',
        phoneNumber: '+1 555 0100',
        customProperties: {'segment': 'gold'},
      );
      // When
      final model = AuthUserMapper.fromEntity(identity);
      final back = AuthUserMapper.toEntity(model);
      // Then
      expect(model.toJson(), {
        'user_id': 'u-1',
        'display_name': 'Ada',
        'email': 'ada@example.com',
      });
      expect(
        back,
        const UserIdentity(
          userId: 'u-1',
          displayName: 'Ada',
          email: 'ada@example.com',
        ),
      );
    });
  });
}
