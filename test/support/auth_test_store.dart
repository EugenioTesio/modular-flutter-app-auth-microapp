import 'package:foundations/foundations.dart';

/// In-memory [SecureKeyValueStore] for the auth micro app's tests.
///
/// Core exports no in-memory store, so tests register this one through
/// `CoreConfiguration.overrides`: as the general [KeyValueStore], and as the
/// auth micro app's [SecureKeyValueStore]. Unit tests pass it directly.
///
/// It records each call by operation and key, never by value, and fails a
/// read, a write, or a delete on demand.
final class AuthTestStore implements SecureKeyValueStore {
  /// Creates an empty store whose operations all succeed.
  AuthTestStore();

  /// Values the store holds, by key.
  final Map<String, String> values = {};

  /// Calls the store received, in order, such as `read auth.session`.
  final List<String> calls = [];

  /// Optional type every read and key check fails with; `null` lets them
  /// succeed.
  StorageExceptionType? failReadsWith;

  /// Optional type every write fails with; `null` lets writes succeed.
  StorageExceptionType? failWritesWith;

  /// Optional type every delete fails with; `null` lets deletes succeed.
  StorageExceptionType? failDeletesWith;

  @override
  Future<Result<String?, StorageException>> read(String key) async {
    calls.add('read $key');
    if (failReadsWith case final type?) {
      return Err(StorageException(type: type, key: key));
    }
    return Ok(values[key]);
  }

  @override
  Future<Result<void, StorageException>> write(String key, String value) async {
    calls.add('write $key');
    if (failWritesWith case final type?) {
      return Err(StorageException(type: type, key: key));
    }
    values[key] = value;
    return const Ok(null);
  }

  @override
  Future<Result<void, StorageException>> delete(String key) async {
    calls.add('delete $key');
    if (failDeletesWith case final type?) {
      return Err(StorageException(type: type, key: key));
    }
    values.remove(key);
    return const Ok(null);
  }

  @override
  Future<Result<bool, StorageException>> containsKey(String key) async {
    calls.add('containsKey $key');
    if (failReadsWith case final type?) {
      return Err(StorageException(type: type, key: key));
    }
    return Ok(values.containsKey(key));
  }
}
