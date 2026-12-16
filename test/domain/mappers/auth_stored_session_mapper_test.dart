// Feature: Stored session mapper
import 'package:auth_microapp/src/data/models/auth_stored_session_model.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:auth_microapp/src/domain/mappers/auth_stored_session_mapper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();

  group('Given a session entity', () {
    test('When it becomes a model, goes to JSON and back, and becomes an '
        'entity again, Then the same session comes back with UTC expiries', () {
      // Given
      final session = AuthTestSessions.ada(now: clock.now());
      // When
      final json = AuthStoredSessionMapper.fromEntity(session).toJson();
      final restored = AuthStoredSessionMapper.toEntity(
        AuthStoredSessionModel.fromJson(json),
      );
      // Then
      expect(restored, session);
      expect(restored.tokens.accessTokenExpiresAt.isUtc, isTrue);
      expect(restored.tokens.refreshTokenExpiresAt.isUtc, isTrue);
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
      final json = AuthStoredSessionMapper.fromEntity(session).toJson();
      // Then
      expect(json['user'], {'user_id': 'u-1'});
    });
  });
}
