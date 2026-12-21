/// Type of reason a stored session can't be read back.
enum AuthStoredSessionExceptionType {
  /// The value isn't a JSON object, or the store couldn't read it.
  unreadable,

  /// A field is missing, empty, or of the wrong type.
  incomplete,

  /// The `version` field isn't one this code reads.
  unknownFormat,
}

/// Exception returned when the stored session can't be read back.
///
/// Use this to tell the restore why it discards the stored session.
///
/// This is **not** a storage exception: a store that can't be read is
/// reported as [AuthStoredSessionExceptionType.unreadable], and every other
/// type says that the value itself is wrong.
///
/// Its description names only the [type], never the stored value.
final class AuthStoredSessionException implements Exception {
  /// Creates a stored-session exception.
  ///
  /// Parameters:
  /// * [type] - Why the value can't be read back.
  const AuthStoredSessionException(this.type);

  /// Reason the value can't be read back.
  final AuthStoredSessionExceptionType type;

  @override
  bool operator ==(Object other) =>
      other is AuthStoredSessionException && other.type == type;

  @override
  int get hashCode => type.hashCode;

  /// Returns a description with the [type] only.
  @override
  String toString() => 'AuthStoredSessionException(${type.name})';
}
