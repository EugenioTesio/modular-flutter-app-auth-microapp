import 'package:foundations/foundations.dart';

/// Value that holds the session's tokens and when each one expires.
///
/// Use this to decide whether a call can use the access token, and whether
/// the session can still be renewed.
///
/// Every expiry is an absolute UTC instant, computed when the answer
/// arrived, never read from a token. Its description says only that the
/// tokens are present.
final class AuthTokens extends Equatable {
  /// Creates a token set.
  ///
  /// Parameters:
  /// * [accessToken] - The opaque access token.
  /// * [accessTokenExpiresAt] - When the access token expires, in UTC.
  /// * [refreshToken] - The opaque refresh token.
  /// * [refreshTokenExpiresAt] - When the refresh token expires, in UTC.
  const AuthTokens({
    required this.accessToken,
    required this.accessTokenExpiresAt,
    required this.refreshToken,
    required this.refreshTokenExpiresAt,
  });

  /// Time before expiry within which the access token is renewed.
  static const Duration renewalMargin = Duration(seconds: 30);

  /// Opaque access token that calls carry.
  final String accessToken;

  /// Instant, in UTC, at which [accessToken] expires.
  final DateTime accessTokenExpiresAt;

  /// Opaque refresh token that renews [accessToken].
  final String refreshToken;

  /// Instant, in UTC, at which [refreshToken] expires.
  final DateTime refreshTokenExpiresAt;

  /// Returns whether the access token expires more than [renewalMargin]
  /// after [now].
  ///
  /// Parameters:
  /// * [now] - The current time.
  bool isAccessTokenUsableAt(DateTime now) =>
      accessTokenExpiresAt.isAfter(now.add(renewalMargin));

  /// Returns whether the refresh token expired at or before [now].
  ///
  /// Parameters:
  /// * [now] - The current time.
  bool isRefreshTokenExpiredAt(DateTime now) =>
      !refreshTokenExpiresAt.isAfter(now);

  @override
  List<Object?> get props => [
    accessToken,
    accessTokenExpiresAt,
    refreshToken,
    refreshTokenExpiresAt,
  ];

  /// Returns a description that says only that both tokens are present.
  @override
  String toString() => 'AuthTokens(access: present, refresh: present)';
}
