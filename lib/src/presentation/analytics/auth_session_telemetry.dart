import 'dart:async';

import 'package:foundations/foundations.dart';

import '../../domain/auth_session_keeper.dart';
import '../../domain/entities/auth_session_event.dart';
import 'auth_analytics_events.dart';

/// Listener that turns the session keeper's events into logs and analytics.
///
/// Use this once per auth micro app: [start] it when the micro app
/// initializes, and [stop] it when it's disposed.
///
/// It logs and records only event types, reasons, and flags, never a
/// username, a password, or a token.
final class AuthSessionTelemetry {
  /// Creates the telemetry.
  ///
  /// Parameters:
  /// * `keeper` - The keeper whose events it records.
  /// * `logger` - The auth micro app's logger.
  /// * `analytics` - The auth micro app's analytics.
  AuthSessionTelemetry({
    required this._keeper,
    required this._logger,
    required this._analytics,
  });

  final AuthSessionKeeper _keeper;
  final AppLogger _logger;
  final Analytics _analytics;
  StreamSubscription<AuthSessionEvent>? _subscription;

  /// Starts recording the keeper's events. Calling it again does nothing.
  void start() => _subscription ??= _keeper.events.listen(_record);

  /// Stops recording.
  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  void _record(AuthSessionEvent event) {
    switch (event) {
      case AuthSessionRestoredEvent(:final signedIn):
        _logger.info('Session restored', context: {'signedIn': signedIn});
      case AuthSignedInEvent():
        _logger.info('Signed in');
        unawaited(_analytics.logEvent(AuthAnalyticsEvents.signInSucceeded));
      case AuthSignInExceptionEvent(:final type):
        unawaited(
          _analytics.logEvent(
            AuthAnalyticsEvents.signInFailed,
            properties: {'exception_type': type.name},
          ),
        );
      case AuthTokensRenewedEvent(:final refreshTokenRotated):
        _logger.debug(
          'Access token renewed',
          context: {'refreshTokenRotated': refreshTokenRotated},
        );
      case AuthLateRenewalDiscardedEvent():
        _logger.info('Late renewal discarded');
      case AuthSessionEndedEvent(:final reason):
        _logger.info('Session ended', context: {'reason': reason.name});
        unawaited(
          _analytics.logEvent(
            AuthAnalyticsEvents.sessionEnded,
            properties: {'reason': AuthAnalyticsEvents.reasonOf(reason)},
          ),
        );
    }
  }
}
