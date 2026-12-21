/// @docImport '../data/data_sources/auth_remote_data_source.dart';
library;

import 'package:foundations/foundations.dart';

/// Type of outcome when signing in, renewing, or revoking doesn't succeed.
///
/// Use this to tell apart the outcomes an [AuthRemoteDataSource] returns.
///
/// This is **not** an API call's outcome: a data source maps those, such as
/// `noConnectivity`, to one of these, and keeps the call's [ApiException] in
/// [AuthException.apiException].
///
/// Built-in: the sign-in screen shows one message per type, and the
/// interceptor ends the session on [tokenRejected] and keeps it on
/// [unreachable] and [backendError].
///
/// Usage from a data source:
/// ```dart
/// return const Err(AuthException(type: AuthExceptionType.accountLocked));
/// ```
enum AuthExceptionType {
  /// The username and password don't match an account.
  invalidCredentials,

  /// The account exists but is locked or disabled.
  accountLocked,

  /// The backend couldn't be reached.
  unreachable,

  /// The refresh token was expired, revoked, retired, or unknown.
  tokenRejected,

  /// Any other answer, including an invalid one.
  backendError,
}

/// Exception returned when the backend doesn't sign the user in, renew the
/// tokens, or revoke them.
///
/// Use this to return an outcome other than success from an
/// [AuthRemoteDataSource], inside an [Err].
///
/// This is **not** [ApiException]: that one describes one call, and this one
/// describes what the auth micro app makes of it. The call's own exception,
/// when there is one, is kept in [apiException].
///
/// Built-in: the auth micro app shows a message for each [type] on the sign-in
/// screen, and stops a call with [apiException] when a renewal can't reach
/// the backend.
///
/// Its description names only the [type], and the type of [apiException],
/// never a username, a password, or a token.
///
/// Usage from a data source:
/// ```dart
/// return const Err(AuthException(type: AuthExceptionType.invalidCredentials));
/// ```
final class AuthException implements Exception {
  /// Creates an auth exception.
  ///
  /// Parameters:
  /// * [type] - The outcome.
  /// * [apiException] - Optional exception of the call the outcome came from.
  const AuthException({required this.type, this.apiException});

  /// Outcome of the attempt.
  final AuthExceptionType type;

  /// Optional exception of the call the outcome came from; `null` when there
  /// was no call, or it gave none.
  final ApiException? apiException;

  @override
  bool operator ==(Object other) =>
      other is AuthException &&
      other.type == type &&
      other.apiException == apiException;

  @override
  int get hashCode => Object.hash(type, apiException);

  /// Returns a description with the [type], and the type of [apiException]
  /// when there is one.
  @override
  String toString() => apiException == null
      ? 'AuthException(${type.name})'
      : 'AuthException(${type.name}, api: ${apiException!.type.name})';
}
