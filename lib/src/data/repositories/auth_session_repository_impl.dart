import 'package:foundations/foundations.dart';

import '../../domain/entities/auth_credentials.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_tokens.dart';
import '../../domain/mappers/auth_stored_session_mapper.dart';
import '../../domain/mappers/auth_user_mapper.dart';
import '../../domain/repositories/auth_session_repository.dart';
import '../../exceptions/auth_exception.dart';
import '../data_sources/auth_remote_data_source.dart';
import '../local/auth_session_local_store.dart';
import '../models/auth_stored_session_model.dart';
import '../models/auth_token_model.dart';

/// Implementation of [AuthSessionRepository] over a remote data source and
/// the secure store.
///
/// It is where models become entities: it turns each [AuthTokenModel] and
/// [AuthStoredSessionModel] into an [AuthSession], and back, through
/// [AuthUserMapper] and [AuthStoredSessionMapper].
///
/// Rules:
/// * A data source that throws, or answers with an invalid token model, gives
///   [AuthExceptionType.backendError].
/// * Expiries are computed from the lifetimes when the answer arrives.
/// * Warnings name a cause, never a value.
final class AuthSessionRepositoryImpl implements AuthSessionRepository {
  /// Creates the repository.
  ///
  /// Parameters:
  /// * `dataSource` - The remote data source.
  /// * `localStore` - The store of the session's value.
  /// * `logger` - The auth micro app's logger.
  /// * `crashReporter` - The auth micro app's crash reporter.
  /// * `now` - The clock expiries are computed from.
  AuthSessionRepositoryImpl({
    required this._dataSource,
    required this._localStore,
    required this._logger,
    required this._crashReporter,
    required this._now,
  });

  static const AuthException _invalidAnswer = AuthException(
    type: AuthExceptionType.backendError,
  );

  final AuthRemoteDataSource _dataSource;
  final AuthSessionLocalStore _localStore;
  final AppLogger _logger;
  final CrashReporter _crashReporter;
  final DateTime Function() _now;

  @override
  Future<AuthSession?> restore() async {
    final stored = await _localStore.read();
    switch (stored) {
      case Err(:final exception):
        await _discard(exception.type.name);
        return null;
      case Ok(value: null):
        return null;
      case Ok(value: final AuthStoredSessionModel model):
        final session = AuthStoredSessionMapper.toEntity(model);
        if (session.tokens.isRefreshTokenExpiredAt(_now().toUtc())) {
          await _discard('expired');
          return null;
        }
        return session;
    }
  }

  @override
  Future<Result<AuthSession, AuthException>> signIn(
    AuthCredentials credentials,
  ) async {
    final Result<AuthTokenModel, AuthException> answer;
    try {
      answer = await _dataSource.signIn(
        username: credentials.username,
        password: credentials.password,
      );
    } on Object {
      return const Err(_invalidAnswer);
    }
    switch (answer) {
      case Err(:final exception):
        return Err(exception);
      case Ok(value: final tokenModel):
        final refreshToken = tokenModel.refreshToken;
        final refreshLifetime = tokenModel.refreshTokenLifetimeSeconds;
        final user = tokenModel.user;
        if (!_isValidAccess(tokenModel) ||
            refreshToken == null ||
            refreshLifetime == null ||
            !_isValidRefresh(refreshToken, refreshLifetime) ||
            user == null ||
            user.userId.isEmpty) {
          return const Err(_invalidAnswer);
        }
        final now = _now().toUtc();
        return Ok(
          AuthSession(
            tokens: AuthTokens(
              accessToken: tokenModel.accessToken,
              accessTokenExpiresAt: now.add(
                Duration(seconds: tokenModel.accessTokenLifetimeSeconds),
              ),
              refreshToken: refreshToken,
              refreshTokenExpiresAt: now.add(
                Duration(seconds: refreshLifetime),
              ),
            ),
            identity: AuthUserMapper.toEntity(user),
          ),
        );
    }
  }

  @override
  Future<Result<AuthSession, AuthException>> renew(AuthSession current) async {
    final Result<AuthTokenModel, AuthException> answer;
    try {
      answer = await _dataSource.renew(
        refreshToken: current.tokens.refreshToken,
      );
    } on Object {
      return const Err(_invalidAnswer);
    }
    switch (answer) {
      case Err(:final exception):
        return Err(exception);
      case Ok(value: final tokenModel):
        final refreshToken = tokenModel.refreshToken;
        final refreshLifetime = tokenModel.refreshTokenLifetimeSeconds;
        final user = tokenModel.user;
        if (!_isValidAccess(tokenModel) ||
            (refreshToken != null &&
                (refreshLifetime == null ||
                    !_isValidRefresh(refreshToken, refreshLifetime))) ||
            (user != null && user.userId.isEmpty)) {
          return const Err(_invalidAnswer);
        }
        final now = _now().toUtc();
        return Ok(
          current.copyWith(
            tokens: AuthTokens(
              accessToken: tokenModel.accessToken,
              accessTokenExpiresAt: now.add(
                Duration(seconds: tokenModel.accessTokenLifetimeSeconds),
              ),
              refreshToken: refreshToken ?? current.tokens.refreshToken,
              refreshTokenExpiresAt: refreshToken == null
                  ? current.tokens.refreshTokenExpiresAt
                  : now.add(Duration(seconds: refreshLifetime!)),
            ),
            identity: user == null ? null : AuthUserMapper.toEntity(user),
          ),
        );
    }
  }

  @override
  Future<void> save(AuthSession session) async {
    final result = await _localStore.write(
      AuthStoredSessionMapper.fromEntity(session),
    );
    if (result case Err(:final exception)) {
      _logger.warning(
        'Session not stored',
        context: {'cause': exception.type.name},
      );
      await _crashReporter.recordError(
        exception,
        null,
        reason: 'auth session not stored',
      );
    }
  }

  @override
  Future<void> delete() async {
    final result = await _localStore.delete();
    if (result case Err(:final exception)) {
      _logger.warning(
        'Session not deleted',
        context: {'cause': exception.type.name},
      );
    }
  }

  @override
  Future<void> revoke(AuthTokens tokens) async {
    Result<void, AuthException> answer;
    try {
      answer = await _dataSource.revoke(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
    } on Object {
      answer = const Err(_invalidAnswer);
    }
    if (answer case Err(:final exception)) {
      _logger.warning(
        'Revocation failed',
        context: {'cause': exception.type.name},
      );
    }
  }

  Future<void> _discard(String cause) async {
    _logger.warning('Stored session discarded', context: {'cause': cause});
    await delete();
  }

  static bool _isValidAccess(AuthTokenModel tokenModel) =>
      tokenModel.accessToken.isNotEmpty &&
      tokenModel.accessTokenLifetimeSeconds > 0;

  static bool _isValidRefresh(String token, int lifetimeSeconds) =>
      token.isNotEmpty && lifetimeSeconds > 0;
}
