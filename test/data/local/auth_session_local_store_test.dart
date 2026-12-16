// Feature: Session local store
import 'dart:convert';

import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/models/auth_stored_session_model.dart';
import 'package:auth_microapp/src/domain/mappers/auth_stored_session_mapper.dart';
import 'package:auth_microapp/src/exceptions/auth_stored_session_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_store.dart';
import '../../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();
  late AuthTestStore store;
  late AuthSessionLocalStore localStore;
  setUp(() {
    store = AuthTestStore();
    localStore = AuthSessionLocalStore(store: store);
  });

  AuthStoredSessionModel model() => AuthStoredSessionMapper.fromEntity(
    AuthTestSessions.ada(now: clock.now()),
  );

  Err<AuthStoredSessionModel?, AuthStoredSessionException> errOf(
    AuthStoredSessionExceptionType type,
  ) => Err(AuthStoredSessionException(type));

  group('Given a local store over the secure store', () {
    test(
      'When it writes, reads, and deletes a session, '
      'Then the same model comes back and only auth.session is used',
      () async {
        // Given
        final written = model();
        // When
        await localStore.write(written);
        final read = await localStore.read();
        await localStore.delete();
        // Then
        final readModel = switch (read) {
          Ok(:final value) => value,
          Err() => null,
        };
        expect(readModel?.toJson(), written.toJson());
        expect(store.calls, [
          'write auth.session',
          'read auth.session',
          'delete auth.session',
        ]);
        expect(store.values, isEmpty);
      },
    );

    test('When a session is written, '
        'Then the value is one versioned JSON object', () async {
      // Given
      // When
      await localStore.write(model());
      // Then
      final json = jsonDecode(
        store.values[AuthSessionLocalStore.key]!,
      ) as Map<String, Object?>;
      expect(json['version'], 1);
      expect(
        json.keys,
        containsAll([
          'access_token',
          'access_token_expires_at',
          'refresh_token',
          'refresh_token_expires_at',
          'user',
        ]),
      );
    });

    test('When nothing is stored, Then a read gives null', () async {
      // Given
      // When
      final read = await localStore.read();
      // Then
      expect(
        read,
        const Ok<AuthStoredSessionModel?, AuthStoredSessionException>(null),
      );
    });

    test('When the store fails, Then a read gives unreadable, '
        "and a write or a delete passes the store's exception on", () async {
      // Given
      store
        ..failReadsWith = StorageExceptionType.unreadable
        ..failWritesWith = StorageExceptionType.unwritable
        ..failDeletesWith = StorageExceptionType.undeletable;
      // When
      final read = await localStore.read();
      final write = await localStore.write(model());
      final delete = await localStore.delete();
      // Then
      expect(read, errOf(AuthStoredSessionExceptionType.unreadable));
      expect(
        write,
        const Err<void, StorageException>(
          StorageException(
            type: StorageExceptionType.unwritable,
            key: AuthSessionLocalStore.key,
          ),
        ),
      );
      expect(
        delete,
        const Err<void, StorageException>(
          StorageException(
            type: StorageExceptionType.undeletable,
            key: AuthSessionLocalStore.key,
          ),
        ),
      );
    });
  });

  group('Given a stored value that is wrong', () {
    final cases = <String, (String, AuthStoredSessionExceptionType)>{
      'not JSON': ('not json {', AuthStoredSessionExceptionType.unreadable),
      'JSON but not an object': (
        '[1, 2]',
        AuthStoredSessionExceptionType.unreadable,
      ),
      'of version 2': (
        '{"version": 2}',
        AuthStoredSessionExceptionType.unknownFormat,
      ),
      'of version 1 with no fields': (
        '{"version": 1}',
        AuthStoredSessionExceptionType.incomplete,
      ),
    };
    for (final MapEntry(key: name, value: (value, type)) in cases.entries) {
      test('When it is $name, Then a read gives ${type.name}', () async {
        // Given
        store.values[AuthSessionLocalStore.key] = value;
        // When
        final read = await localStore.read();
        // Then
        expect(read, errOf(type));
      });
    }

    test('When the exception is printed, Then only its type shows', () {
      // Given
      const exception = AuthStoredSessionException(
        AuthStoredSessionExceptionType.incomplete,
      );
      // When
      final text = exception.toString();
      // Then
      expect(text, 'AuthStoredSessionException(incomplete)');
    });
  });
}
