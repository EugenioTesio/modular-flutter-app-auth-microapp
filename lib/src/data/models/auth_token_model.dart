/// @docImport '../data_sources/auth_remote_data_source.dart';
library;

import 'package:foundations/foundations.dart';

import 'auth_user_model.dart';

/// Model that a data source returns for a successful sign-in or renewal.
///
/// Use this to answer [AuthRemoteDataSource.signIn] and
/// [AuthRemoteDataSource.renew]. Its JSON follows an OAuth 2.0 token
/// response, so a data source usually builds it with
/// [AuthTokenModel.fromJson].
///
/// This is **not** the stored session, and not an entity: the auth micro app
/// turns it into the session's tokens, computing each expiry from the
/// lifetimes when the answer arrives.
///
/// Rules:
/// * A sign-in answer has both tokens, both lifetimes, and a [user].
/// * A renewal answer has an access token and its lifetime. Without a
///   [refreshToken], the current refresh token and its expiry stay; without a
///   [user], the stored user stays.
/// * Every lifetime is in whole seconds, and greater than 0.
/// * An answer that breaks these rules is treated as a backend error.
/// * Its description says only which values are present, never a token.
///
/// JSON shape:
/// ```json
/// {
///   "access_token": "…",
///   "expires_in": 900,
///   "refresh_token": "…",
///   "refresh_expires_in": 2592000,
///   "user": {"user_id": "u-1f6c0a2e", "display_name": "Ada"}
/// }
/// ```
///
/// Usage from a data source:
/// ```dart
/// final body = response.body! as Map<String, Object?>;
/// return Ok(AuthTokenModel.fromJson(body));
/// ```
final class AuthTokenModel extends Equatable {
  /// Creates a token model.
  ///
  /// Parameters:
  /// * [accessToken] - The new access token.
  /// * [accessTokenLifetimeSeconds] - How long the access token lasts, in
  ///   whole seconds.
  /// * [refreshToken] - Optional new refresh token; `null` keeps the current
  ///   one on a renewal.
  /// * [refreshTokenLifetimeSeconds] - Optional lifetime of [refreshToken], in
  ///   whole seconds; required with it.
  /// * [user] - Optional user the tokens belong to; required on sign-in, and
  ///   `null` keeps the stored one on a renewal.
  const AuthTokenModel({
    required this.accessToken,
    required this.accessTokenLifetimeSeconds,
    this.refreshToken,
    this.refreshTokenLifetimeSeconds,
    this.user,
  });

  /// Creates a token model from a JSON token response.
  ///
  /// Parameters:
  /// * [json] - An object with `access_token` and `expires_in`, and
  ///   optionally `refresh_token`, `refresh_expires_in`, and `user`.
  ///
  /// Throws a [FormatException] that names the field when a required field
  /// is missing, when a token is empty, or when a field has the wrong type.
  /// The message never holds a value.
  factory AuthTokenModel.fromJson(Map<String, Object?> json) => AuthTokenModel(
    accessToken: switch (json['access_token']) {
      final String value when value.isNotEmpty => value,
      _ => throw const FormatException(
        'AuthTokenModel: access_token is missing, empty, or not a string',
      ),
    },
    accessTokenLifetimeSeconds: switch (json['expires_in']) {
      final int value => value,
      _ => throw const FormatException(
        'AuthTokenModel: expires_in is missing or not an integer',
      ),
    },
    refreshToken: switch (json['refresh_token']) {
      null => null,
      final String value when value.isNotEmpty => value,
      _ => throw const FormatException(
        'AuthTokenModel: refresh_token is empty or not a string',
      ),
    },
    refreshTokenLifetimeSeconds: switch (json['refresh_expires_in']) {
      final int? value => value,
      _ => throw const FormatException(
        'AuthTokenModel: refresh_expires_in is not an integer',
      ),
    },
    user: switch (json['user']) {
      null => null,
      final Map<String, Object?> value => AuthUserModel.fromJson(value),
      _ => throw const FormatException('AuthTokenModel: user is not an object'),
    },
  );

  /// Opaque access token.
  final String accessToken;

  /// How long [accessToken] lasts from now, in whole seconds.
  final int accessTokenLifetimeSeconds;

  /// Optional opaque refresh token; `null` keeps the current one.
  final String? refreshToken;

  /// Optional lifetime of [refreshToken] from now, in whole seconds.
  final int? refreshTokenLifetimeSeconds;

  /// Optional user the tokens belong to; `null` keeps the stored one.
  final AuthUserModel? user;

  /// Returns the JSON token response of this model, leaving out absent
  /// values.
  Map<String, Object?> toJson() => {
    'access_token': accessToken,
    'expires_in': accessTokenLifetimeSeconds,
    'refresh_token': ?refreshToken,
    'refresh_expires_in': ?refreshTokenLifetimeSeconds,
    'user': ?user?.toJson(),
  };

  @override
  List<Object?> get props => [
    accessToken,
    accessTokenLifetimeSeconds,
    refreshToken,
    refreshTokenLifetimeSeconds,
    user,
  ];

  /// Returns a description that says only which values are present.
  @override
  String toString() =>
      'AuthTokenModel(access: present, '
      'refresh: ${refreshToken == null ? 'absent' : 'present'}, '
      'user: ${user == null ? 'absent' : 'present'})';
}
