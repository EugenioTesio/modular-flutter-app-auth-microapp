import 'dart:convert';

import 'package:foundations/foundations.dart';

import '../../exceptions/auth_stored_session_exception.dart';
import '../models/auth_stored_session_model.dart';

/// Store of the session under one key of the secure store, as an
/// [AuthStoredSessionModel] in JSON.
///
/// Use this to read, write, and delete the stored session. It reaches only
/// [key], the one key the auth micro app declares.
final class AuthSessionLocalStore {
  /// Creates a local store.
  ///
  /// Parameters:
  /// * `store` - The auth micro app's secure store.
  const AuthSessionLocalStore({required this._store});

  /// Key under which the session is stored.
  static const String key = 'auth.session';

  static const AuthStoredSessionException _unreadable =
      AuthStoredSessionException(AuthStoredSessionExceptionType.unreadable);

  final SecureKeyValueStore _store;

  /// Reads the stored session.
  ///
  /// Returns an [Ok] with the model, or `null` when nothing is stored. Returns
  /// an [Err] whose type is:
  /// * [AuthStoredSessionExceptionType.unreadable] when the store can't be
  ///   read, or the value isn't a JSON object;
  /// * [AuthStoredSessionExceptionType.unknownFormat] when its `version`
  ///   isn't [AuthStoredSessionModel.version];
  /// * [AuthStoredSessionExceptionType.incomplete] when a field is missing,
  ///   empty, or of the wrong type.
  Future<Result<AuthStoredSessionModel?, AuthStoredSessionException>>
  read() async {
    final String? value;
    final result = await _store.read(key);
    switch (result) {
      case Err():
        return const Err(_unreadable);
      case Ok(value: final read):
        value = read;
    }
    if (value == null) return const Ok(null);
    final Object? json;
    try {
      json = jsonDecode(value);
    } on FormatException {
      return const Err(_unreadable);
    }
    if (json is! Map<String, Object?>) return const Err(_unreadable);
    if (json['version'] != AuthStoredSessionModel.version) {
      return const Err(
        AuthStoredSessionException(
          AuthStoredSessionExceptionType.unknownFormat,
        ),
      );
    }
    try {
      return Ok(AuthStoredSessionModel.fromJson(json));
    } on FormatException {
      return const Err(
        AuthStoredSessionException(AuthStoredSessionExceptionType.incomplete),
      );
    }
  }

  /// Writes a session.
  ///
  /// Parameters:
  /// * [model] - The session to store.
  ///
  /// Returns an [Ok], or an [Err] with the store's [StorageException].
  Future<Result<void, StorageException>> write(AuthStoredSessionModel model) =>
      _store.write(key, jsonEncode(model.toJson()));

  /// Deletes the stored session.
  ///
  /// Returns an [Ok], or an [Err] with the store's [StorageException].
  Future<Result<void, StorageException>> delete() => _store.delete(key);
}
