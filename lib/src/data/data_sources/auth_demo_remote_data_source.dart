import 'dart:convert';
import 'dart:math';

import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import '../models/auth_token_model.dart';
import '../models/auth_user_model.dart';
import 'auth_remote_data_source.dart';

/// Data source that answers like a backend, with demo accounts and no
/// network calls.
///
/// Use this to run the auth micro app before a backend exists: in its
/// example, in a micro app's example, and in tests. In a test, register one
/// with other settings under `auth` before the auth micro app initializes.
///
/// This is **not** a mock of a real backend's protocol: it only answers the
/// [AuthRemoteDataSource] contract.
///
/// Built-in: for now the auth micro app registers one in `Injector.I` under
/// its id, `auth`, with access tokens that last 60 seconds and refresh tokens
/// that last 5 minutes. It refuses to start with it in the production
/// environment.
///
/// Accounts:
/// * `ada`, password `demo-pass-1`, user id `u-1f6c0a2e`.
/// * `grace`, password `demo-pass-2`, user id `u-8b41d7c3`.
///
/// Usernames that reproduce an outcome, with any non-empty password:
/// * `demo.locked`: [AuthExceptionType.accountLocked].
/// * `demo.offline`: [AuthExceptionType.unreachable], with an
///   [ApiExceptionType.noConnectivity] call exception.
/// * `demo.error`: [AuthExceptionType.backendError], with an
///   [ApiExceptionType.serverError] call exception and status 503.
/// * Any other combination: [AuthExceptionType.invalidCredentials].
///
/// Rules:
/// * Every answer comes after [delay], and no call leaves the device.
/// * Tokens are random, from [Random.secure], and hold no user id, name, or
///   email. A refresh token carries its own expiry, so renewal works after a
///   restart until it expires.
/// * A renewal returns a new access token and a new refresh token with a full
///   lifetime, and retires the old refresh token. It returns no user.
/// * An expired, malformed, retired, or revoked refresh token is rejected
///   with [AuthExceptionType.tokenRejected].
/// * Retired and revoked tokens are remembered only while the app runs.
///
/// Usage from a test, in a micro app listed before the auth micro app:
/// ```dart
/// @override
/// Future<void> initialize() async {
///   Injector.I.registerSingleton<AuthRemoteDataSource>(
///     AuthDemoRemoteDataSource(delay: Duration.zero),
///     instanceName: AuthMicroApp.microAppId,
///   );
/// }
/// ```
final class AuthDemoRemoteDataSource implements AuthRemoteDataSource {
  /// Creates a demo data source.
  ///
  /// Parameters:
  /// * [delay] - How long each answer takes; defaults to 600 milliseconds.
  /// * [accessTokenLifetime] - How long an access token lasts, counted in
  ///   whole seconds; defaults to 15 minutes.
  /// * [refreshTokenLifetime] - How long a refresh token lasts, counted in
  ///   whole seconds; defaults to 30 days.
  /// * `now` - The clock that decides whether a refresh token expired;
  ///   defaults to [DateTime.now].
  AuthDemoRemoteDataSource({
    this.delay = const Duration(milliseconds: 600),
    this.accessTokenLifetime = const Duration(minutes: 15),
    this.refreshTokenLifetime = const Duration(days: 30),
    this._now = DateTime.now,
  });

  static const String _accessTokenPrefix = 'demo-at-';
  static const String _refreshTokenPrefix = 'demo-rt-';
  static const int _randomLength = 22;

  static const Map<String, ({String password, AuthUserModel user})> _accounts =
      {
        'ada': (
          password: 'demo-pass-1',
          user: AuthUserModel(
            userId: 'u-1f6c0a2e',
            displayName: 'Ada Demo',
            email: 'ada@example.com',
          ),
        ),
        'grace': (
          password: 'demo-pass-2',
          user: AuthUserModel(
            userId: 'u-8b41d7c3',
            displayName: 'Grace Demo',
            email: 'grace@example.com',
          ),
        ),
      };

  /// How long each answer takes.
  final Duration delay;

  /// How long an access token lasts, counted in whole seconds.
  final Duration accessTokenLifetime;

  /// How long a refresh token lasts, counted in whole seconds.
  final Duration refreshTokenLifetime;

  final DateTime Function() _now;
  final Random _random = Random.secure();
  final Set<String> _retiredRefreshTokens = {};
  final Set<String> _revokedRefreshTokens = {};
  final Set<String> _revokedAccessTokens = {};

  @override
  Future<Result<AuthTokenModel, AuthException>> signIn({
    required String username,
    required String password,
  }) async {
    await Future<void>.delayed(delay);
    if (password.isNotEmpty) {
      switch (username) {
        case 'demo.locked':
          return const Err(
            AuthException(type: AuthExceptionType.accountLocked),
          );
        case 'demo.offline':
          return const Err(
            AuthException(
              type: AuthExceptionType.unreachable,
              apiException: ApiException(type: ApiExceptionType.noConnectivity),
            ),
          );
        case 'demo.error':
          return const Err(
            AuthException(
              type: AuthExceptionType.backendError,
              apiException: ApiException(
                type: ApiExceptionType.serverError,
                statusCode: 503,
              ),
            ),
          );
      }
    }
    final account = _accounts[username];
    if (account == null || account.password != password) {
      return const Err(
        AuthException(type: AuthExceptionType.invalidCredentials),
      );
    }
    return Ok(_tokenModel(user: account.user));
  }

  @override
  Future<Result<AuthTokenModel, AuthException>> renew({
    required String refreshToken,
  }) async {
    await Future<void>.delayed(delay);
    final expiresAt = _expiryOf(refreshToken);
    if (expiresAt == null ||
        !expiresAt.isAfter(_now()) ||
        _retiredRefreshTokens.contains(refreshToken) ||
        _revokedRefreshTokens.contains(refreshToken)) {
      return const Err(AuthException(type: AuthExceptionType.tokenRejected));
    }
    _retiredRefreshTokens.add(refreshToken);
    return Ok(_tokenModel());
  }

  @override
  Future<Result<void, AuthException>> revoke({
    required String accessToken,
    required String refreshToken,
  }) async {
    await Future<void>.delayed(delay);
    _revokedAccessTokens.add(accessToken);
    _revokedRefreshTokens.add(refreshToken);
    return const Ok(null);
  }

  AuthTokenModel _tokenModel({AuthUserModel? user}) {
    final refreshSeconds = refreshTokenLifetime.inSeconds;
    final refreshExpiresAt = _now().toUtc().add(
      Duration(seconds: refreshSeconds),
    );
    return AuthTokenModel(
      accessToken: '$_accessTokenPrefix${_randomPart()}',
      accessTokenLifetimeSeconds: accessTokenLifetime.inSeconds,
      refreshToken:
          '$_refreshTokenPrefix${_randomPart()}-'
          '${refreshExpiresAt.millisecondsSinceEpoch.toRadixString(36)}',
      refreshTokenLifetimeSeconds: refreshSeconds,
      user: user,
    );
  }

  String _randomPart() => base64Url
      .encode(List<int>.generate(16, (_) => _random.nextInt(256)))
      .substring(0, _randomLength);

  // The expiry follows the last '-': the random part may contain '-', and
  // base 36 never does.
  DateTime? _expiryOf(String refreshToken) {
    if (!refreshToken.startsWith(_refreshTokenPrefix)) return null;
    final separator = refreshToken.lastIndexOf('-');
    if (separator - _refreshTokenPrefix.length != _randomLength) return null;
    final milliseconds = int.tryParse(
      refreshToken.substring(separator + 1),
      radix: 36,
    );
    if (milliseconds == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }
}
