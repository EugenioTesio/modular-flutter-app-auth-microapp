import 'package:foundations/foundations.dart';

import '../../domain/auth_session_keeper.dart';
import '../../domain/entities/auth_session_end_reason.dart';
import '../../domain/use_cases/renew_tokens.dart';
import '../../exceptions/auth_exception.dart';

/// The auth micro app's [ApiCallInterceptor]: it sets the signed-in user's
/// access token on each call, renews it when it is about to expire, and on a
/// `401` renews it and asks for one retry.
///
/// Hosts never create one: they list `AuthMicroApp.apiCallInterceptor` last
/// among their API interceptors. The token is written only into a call's
/// headers; it is never returned, logged, or published.
final class AuthApiCallInterceptor implements ApiCallInterceptor {
  /// Creates the interceptor.
  ///
  /// Parameters:
  /// * `ownerId` - Id of the auth micro app, whose calls pass unchanged.
  /// * `keeper` - The keeper that holds the session.
  /// * `now` - The current time.
  /// * `renew` - Renews the tokens, or joins the renewal in flight.
  /// * `endSession` - Ends the session with a reason.
  AuthApiCallInterceptor({
    required this._ownerId,
    required this._keeper,
    required this._now,
    required this._renew,
    required this._endSession,
  });

  final String _ownerId;
  final AuthSessionKeeper _keeper;
  final DateTime Function() _now;
  final Future<AuthRenewalOutcome> Function() _renew;
  final Future<void> Function(AuthSessionEndReason reason) _endSession;

  /// Epoch of the session in which each call was given a token.
  final Expando<int> _tokenEpochs = Expando('auth token epochs');

  static const _unauthorized = ApiException(
    type: ApiExceptionType.unauthorized,
  );

  @override
  Future<void> onRequest(ApiCall call, ApiCallRequestHandler handler) async {
    if (call.owner == _ownerId) {
      handler.next(call);
      return;
    }
    await _keeper.restored;
    final session = _keeper.current;
    if (session == null) {
      handler.next(call);
      return;
    }
    final epoch = _keeper.epoch;
    final now = _now().toUtc();
    if (session.tokens.isRefreshTokenExpiredAt(now)) {
      await _endSession(AuthSessionEndReason.expired);
      handler.reject(_unauthorized);
      return;
    }
    if (session.tokens.isAccessTokenUsableAt(now)) {
      _setToken(call, session.tokens.accessToken, epoch);
      handler.next(call);
      return;
    }
    final outcome = await _renew();
    switch (outcome) {
      case AuthRenewalSucceeded(:final session):
        _setToken(call, session.tokens.accessToken, epoch);
        handler.next(call);
      case AuthRenewalDiscarded() || AuthRenewalRejected():
        handler.reject(_unauthorized);
      case AuthRenewalUnavailable(:final exception):
        handler.reject(_apiExceptionOf(exception));
    }
  }

  @override
  Future<void> onError(
    ApiCall call,
    ApiException exception,
    ApiCallErrorHandler handler,
  ) async {
    final session = _keeper.current;
    final sentEpoch = _tokenEpochs[call];
    if (call.owner == _ownerId ||
        exception.type != ApiExceptionType.unauthorized ||
        call.isRetry ||
        session == null ||
        sentEpoch != _keeper.epoch) {
      handler.next(exception);
      return;
    }
    if (session.tokens.isRefreshTokenExpiredAt(_now().toUtc())) {
      await _endSession(AuthSessionEndReason.expired);
      handler.next(exception);
      return;
    }
    final currentBearer = 'Bearer ${session.tokens.accessToken}';
    if (call.headers['Authorization'] != currentBearer) {
      handler.retry();
      return;
    }
    final outcome = await _renew();
    switch (outcome) {
      case AuthRenewalSucceeded():
        handler.retry();
      case AuthRenewalDiscarded() ||
          AuthRenewalRejected() ||
          AuthRenewalUnavailable():
        handler.next(exception);
    }
  }

  void _setToken(ApiCall call, String accessToken, int epoch) {
    call.headers['Authorization'] = 'Bearer $accessToken';
    _tokenEpochs[call] = epoch;
  }

  static ApiException _apiExceptionOf(AuthException exception) =>
      exception.apiException ??
      ApiException(
        type: exception.type == AuthExceptionType.unreachable
            ? ApiExceptionType.noConnectivity
            : ApiExceptionType.serverError,
      );
}
