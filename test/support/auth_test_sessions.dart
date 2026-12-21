import 'dart:convert';

import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:auth_microapp/src/domain/entities/auth_tokens.dart';
import 'package:auth_microapp/src/domain/mappers/auth_stored_session_mapper.dart';
import 'package:foundations/foundations.dart';

/// Sessions the auth micro app's unit tests start from.
abstract final class AuthTestSessions {
  /// Returns the JSON value the local store keeps for [session].
  ///
  /// Parameters:
  /// * [session] - The session to store.
  static String stored(AuthSession session) =>
      jsonEncode(AuthStoredSessionMapper.fromEntity(session).toJson());

  /// Access token of [ada].
  static const String adaAccessToken = 'test-at-ada';

  /// Refresh token of [ada], in the demo data source's format and valid
  /// there until 2100, so the demo renews it too.
  static const String adaRefreshToken =
      'demo-rt-test-refresh-token-ada-1gcmxpmo0';

  /// Identity of [ada].
  static const UserIdentity adaIdentity = UserIdentity(
    userId: 'u-1f6c0a2e',
    displayName: 'Ada Demo',
    email: 'ada@example.com',
  );

  /// Identity of [grace].
  static const UserIdentity graceIdentity = UserIdentity(
    userId: 'u-8b41d7c3',
    displayName: 'Grace Demo',
    email: 'grace@example.com',
  );

  /// Returns a session for Ada whose tokens expire after the given times.
  ///
  /// Parameters:
  /// * [now] - The time the session was issued.
  /// * [accessTokenLifetime] - How long the access token lasts.
  /// * [refreshTokenLifetime] - How long the refresh token lasts.
  static AuthSession ada({
    required DateTime now,
    Duration accessTokenLifetime = const Duration(minutes: 15),
    Duration refreshTokenLifetime = const Duration(days: 30),
  }) => AuthSession(
    tokens: AuthTokens(
      accessToken: adaAccessToken,
      accessTokenExpiresAt: now.toUtc().add(accessTokenLifetime),
      refreshToken: adaRefreshToken,
      refreshTokenExpiresAt: now.toUtc().add(refreshTokenLifetime),
    ),
    identity: adaIdentity,
  );

  /// Returns a session for Grace issued at [now].
  ///
  /// Parameters:
  /// * [now] - The time the session was issued.
  static AuthSession grace({required DateTime now}) => AuthSession(
    tokens: AuthTokens(
      accessToken: 'test-at-grace',
      accessTokenExpiresAt: now.toUtc().add(const Duration(minutes: 15)),
      refreshToken: 'test-rt-grace',
      refreshTokenExpiresAt: now.toUtc().add(const Duration(days: 30)),
    ),
    identity: graceIdentity,
  );
}
