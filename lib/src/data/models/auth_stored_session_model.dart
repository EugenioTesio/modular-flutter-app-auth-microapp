/// @docImport '../../domain/entities/auth_session.dart';
library;

import 'auth_user_model.dart';

/// Model of the session as it is kept in the secure store, one versioned JSON
/// object.
///
/// Use this to write the session with [toJson], and to read it back with
/// [AuthStoredSessionModel.fromJson] once [version] has been checked.
///
/// This is **not** [AuthSession], the entity the rest of the auth micro app
/// uses: the repository converts between them, so the model knows no entity.
///
/// Rules:
/// * Expiries are stored as UTC ISO-8601 instants, and read back in UTC.
/// * The user keeps only its id, display name, and email.
/// * Its description says only that the values are present.
final class AuthStoredSessionModel {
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

  /// Returns a description that says only that the values are present.
  @override
  String toString() => 'AuthStoredSessionModel(tokens: present, user: present)';
}
