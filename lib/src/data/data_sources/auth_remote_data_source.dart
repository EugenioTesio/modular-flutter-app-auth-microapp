/// @docImport 'auth_demo_remote_data_source.dart';
library;

import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import '../models/auth_token_model.dart';

/// Contract through which the auth micro app signs the user in, renews the
/// tokens, and revokes them.
///
/// Use this to connect the auth micro app to a backend. The auth micro app
/// owns the implementation: it registers it in `Injector.I` under its id,
/// `auth`, and resolves it from there when it initializes. A test that
/// registers its own under `auth` first replaces it.
///
/// This is **not** the API client: a real implementation sends its calls
/// through the auth micro app's [ApiClient], which it reads when called, as
/// `Injector.I.get<ApiClient>(instanceName: 'auth')!`.
///
/// Built-in: [AuthDemoRemoteDataSource], which answers with demo accounts
/// and makes no network call. For now it is the one the auth micro app
/// registers, and the auth micro app refuses to start with it in the
/// production environment.
///
/// Rules:
/// * Every method answers with a [Result] and never throws. A method that
///   throws is treated as [AuthExceptionType.backendError].
/// * [signIn] answers [AuthExceptionType.invalidCredentials] for an unknown
///   combination, [AuthExceptionType.accountLocked] for a locked or disabled
///   account, [AuthExceptionType.unreachable] when the backend can't be
///   reached, and [AuthExceptionType.backendError] for anything else.
/// * [renew] answers [AuthExceptionType.tokenRejected] for an expired,
///   revoked, retired, or unknown refresh token, and
///   [AuthExceptionType.unreachable] or [AuthExceptionType.backendError] as
///   above.
/// * [revoke] is best effort: its outcome is only logged.
/// * The user id is opaque and stable, never an email address or a phone
///   number.
/// * No method logs a username, a password, or a token.
///
/// Usage from a data source:
/// ```dart
/// final class MyRemoteDataSource implements AuthRemoteDataSource {
///   @override
///   Future<Result<AuthTokenModel, AuthException>> signIn({
///     required String username,
///     required String password,
///   }) async {
///     final client = Injector.I.get<ApiClient>(instanceName: 'auth')!;
///     // Send the call. On success, return
///     // Ok(AuthTokenModel.fromJson(body)); otherwise an AuthException.
///   }
///   // renew and revoke follow the same pattern.
/// }
/// ```
abstract interface class AuthRemoteDataSource {
  /// Signs a user in with a username and a password.
  ///
  /// Parameters:
  /// * [username] - The username, trimmed of spaces around it.
  /// * [password] - The password, as typed.
  ///
  /// Returns an [Ok] with a token model that has both tokens, both lifetimes,
  /// and a user, or an [Err] with the [AuthException] that says why not.
  Future<Result<AuthTokenModel, AuthException>> signIn({
    required String username,
    required String password,
  });

  /// Renews the tokens with a refresh token.
  ///
  /// Parameters:
  /// * [refreshToken] - The current refresh token.
  ///
  /// Returns an [Ok] with a token model that has at least an access token and
  /// its lifetime, or an [Err] with the [AuthException] that says why not.
  Future<Result<AuthTokenModel, AuthException>> renew({
    required String refreshToken,
  });

  /// Revokes an access token and a refresh token.
  ///
  /// Parameters:
  /// * [accessToken] - The access token to revoke.
  /// * [refreshToken] - The refresh token to revoke.
  ///
  /// Returns an [Ok] when both are revoked, or an [Err] with the
  /// [AuthException] that says why not. The outcome is only logged.
  Future<Result<void, AuthException>> revoke({
    required String accessToken,
    required String refreshToken,
  });
}
