import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import '../entities/auth_credentials.dart';
import '../entities/auth_session.dart';
import '../entities/auth_tokens.dart';

/// Contract through which the domain reaches the backend and the stored
/// session.
///
/// Use this from the use cases. The data layer implements it.
///
/// No method throws, and no method logs a username, a password, or a token.
abstract interface class AuthSessionRepository {
  /// Reads the stored session.
  ///
  /// Returns the session, or `null` when there is none or it was discarded:
  /// an unreadable, incomplete, unknown, or expired session is deleted, with
  /// a warning that names the cause.
  Future<AuthSession?> restore();

  /// Signs in.
  ///
  /// Parameters:
  /// * [credentials] - What the user typed.
  ///
  /// Returns an [Ok] with the new session, its expiries computed when the
  /// answer arrived, or an [Err] with the [AuthException]. Stores nothing.
  Future<Result<AuthSession, AuthException>> signIn(
    AuthCredentials credentials,
  );

  /// Renews a session's tokens.
  ///
  /// Parameters:
  /// * [current] - The session to renew; its refresh token and identity are
  ///   kept when the answer brings none.
  ///
  /// Returns an [Ok] with the renewed session, or an [Err] with the
  /// [AuthException]. Stores nothing.
  Future<Result<AuthSession, AuthException>> renew(AuthSession current);

  /// Stores a session.
  ///
  /// Parameters:
  /// * [session] - The session to store.
  ///
  /// A write that doesn't succeed is warned about and reported as a handled
  /// error, never thrown.
  Future<void> save(AuthSession session);

  /// Deletes the stored session.
  ///
  /// A delete that doesn't succeed is warned about, never thrown.
  Future<void> delete();

  /// Revokes tokens.
  ///
  /// Parameters:
  /// * [tokens] - The tokens to revoke.
  ///
  /// An outcome other than success is warned about by type, never thrown.
  Future<void> revoke(AuthTokens tokens);
}
