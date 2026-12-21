import '../../data/models/auth_stored_session_model.dart';
import '../entities/auth_session.dart';
import '../entities/auth_tokens.dart';
import 'auth_user_mapper.dart';

/// Mapper that converts between [AuthStoredSessionModel] and the
/// [AuthSession] entity.
///
/// Use this to store a session and to restore it, so neither the model nor
/// the entity knows the other.
///
/// Expiries are written in UTC. The user goes through [AuthUserMapper].
abstract final class AuthStoredSessionMapper {
  /// Returns the session entity of a stored session.
  ///
  /// Parameters:
  /// * [model] - The session read from the secure store.
  static AuthSession toEntity(AuthStoredSessionModel model) => AuthSession(
    tokens: AuthTokens(
      accessToken: model.accessToken,
      accessTokenExpiresAt: model.accessTokenExpiresAt,
      refreshToken: model.refreshToken,
      refreshTokenExpiresAt: model.refreshTokenExpiresAt,
    ),
    identity: AuthUserMapper.toEntity(model.user),
  );

  /// Returns the model to store for a session.
  ///
  /// Parameters:
  /// * [session] - The session to store.
  static AuthStoredSessionModel fromEntity(AuthSession session) =>
      AuthStoredSessionModel(
        accessToken: session.tokens.accessToken,
        accessTokenExpiresAt: session.tokens.accessTokenExpiresAt.toUtc(),
        refreshToken: session.tokens.refreshToken,
        refreshTokenExpiresAt: session.tokens.refreshTokenExpiresAt.toUtc(),
        user: AuthUserMapper.fromEntity(session.identity),
      );
}
