import 'package:foundations/foundations.dart';

import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_tokens.dart';
import 'auth_user_model.dart';

/// Model of the session as it is kept in the secure store, one versioned JSON
/// object.
///
/// Use this to write the session with [toJson], and to read it back with
/// [AuthStoredSessionModel.fromJson] once [version] has been checked.
///
/// This is **not** [AuthSession], the entity the rest of the auth micro app
/// uses: [AuthStoredSessionModel.fromEntity] and [toEntity] convert between
/// them.
///
/// Rules:
/// * Expiries are stored as UTC ISO-8601 instants, and read back in UTC.
/// * The user keeps only its id, display name, and email.
/// * Its description says only that the values are present.
final class AuthStoredSessionModel extends Equatable {
  /// Creates a stored-session model.
  ///
  /// Parameters:
  /// * [accessToken] - The opaque access token.
  /// * [accessTokenExpiresAt] - When the access token expires.
  /// * [refreshToken] - The opaque refresh token.
  /// * [refreshTokenExpiresAt] - When the refresh token expires.
  /// * [user] - Who the session belongs to.
  const AuthStoredSessionModel({
    required this.accessToken,
    required this.accessTokenExpiresAt,
    required this.refreshToken,
    required this.refreshTokenExpiresAt,
    required this.user,
  });

  /// Creates a stored-session model from a stored JSON object.
  ///
  /// Parameters:
  /// * [json] - The decoded object. Its `version` is checked by the caller.
  ///
  /// Throws a [FormatException] that names the field when a field is missing,
  /// empty, or of the wrong type, or when an expiry isn't an instant. The
  /// message never holds a value.
  factory AuthStoredSessionModel.fromJson(Map<String, Object?> json) =>
      AuthStoredSessionModel(
        accessToken: switch (json['access_token']) {
          final String value when value.isNotEmpty => value,
          _ => throw const FormatException(
            'AuthStoredSessionModel: access_token is missing or empty',
          ),
        },
        accessTokenExpiresAt: switch (json['access_token_expires_at']) {
          final String value when DateTime.tryParse(value) != null =>
            DateTime.parse(value).toUtc(),
          _ => throw const FormatException(
            'AuthStoredSessionModel: access_token_expires_at is not an instant',
          ),
        },
        refreshToken: switch (json['refresh_token']) {
          final String value when value.isNotEmpty => value,
          _ => throw const FormatException(
            'AuthStoredSessionModel: refresh_token is missing or empty',
          ),
        },
        refreshTokenExpiresAt: switch (json['refresh_token_expires_at']) {
          final String value when DateTime.tryParse(value) != null =>
            DateTime.parse(value).toUtc(),
          _ => throw const FormatException(
            'AuthStoredSessionModel: refresh_token_expires_at is not an '
            'instant',
          ),
        },
        user: switch (json['user']) {
          final Map<String, Object?> value => AuthUserModel.fromJson(value),
          _ => throw const FormatException(
            'AuthStoredSessionModel: user is missing or not an object',
          ),
        },
      );

  /// Creates a stored-session model from the entity.
  ///
  /// Parameters:
  /// * [session] - The session to store.
  factory AuthStoredSessionModel.fromEntity(AuthSession session) =>
      AuthStoredSessionModel(
        accessToken: session.tokens.accessToken,
        accessTokenExpiresAt: session.tokens.accessTokenExpiresAt.toUtc(),
        refreshToken: session.tokens.refreshToken,
        refreshTokenExpiresAt: session.tokens.refreshTokenExpiresAt.toUtc(),
        user: AuthUserModel.fromEntity(session.identity),
      );

  /// Format version this code writes and reads.
  static const int version = 1;

  /// Opaque access token.
  final String accessToken;

  /// Instant, in UTC, at which [accessToken] expires.
  final DateTime accessTokenExpiresAt;

  /// Opaque refresh token.
  final String refreshToken;

  /// Instant, in UTC, at which [refreshToken] expires.
  final DateTime refreshTokenExpiresAt;

  /// User the session belongs to.
  final AuthUserModel user;

  /// Returns the JSON object to store, with [version].
  Map<String, Object?> toJson() => {
    'version': version,
    'access_token': accessToken,
    'access_token_expires_at': accessTokenExpiresAt.toUtc().toIso8601String(),
    'refresh_token': refreshToken,
    'refresh_token_expires_at': refreshTokenExpiresAt.toUtc().toIso8601String(),
    'user': user.toJson(),
  };

  /// Returns the session entity.
  AuthSession toEntity() => AuthSession(
    tokens: AuthTokens(
      accessToken: accessToken,
      accessTokenExpiresAt: accessTokenExpiresAt,
      refreshToken: refreshToken,
      refreshTokenExpiresAt: refreshTokenExpiresAt,
    ),
    identity: user.toEntity(),
  );

  @override
  List<Object?> get props => [
    accessToken,
    accessTokenExpiresAt,
    refreshToken,
    refreshTokenExpiresAt,
    user,
  ];

  /// Returns a description that says only that the values are present.
  @override
  String toString() => 'AuthStoredSessionModel(tokens: present, user: present)';
}
