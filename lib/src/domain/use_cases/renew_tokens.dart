import 'dart:async';

import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import '../auth_session_keeper.dart';
import '../entities/auth_session.dart';
import '../entities/auth_session_end_reason.dart';
import '../events/auth_session_event.dart';
import '../repositories/auth_session_repository.dart';
import 'end_session.dart';

/// Outcome of a token renewal.
sealed class AuthRenewalOutcome {
  /// Creates a renewal outcome.
  const AuthRenewalOutcome();
}

/// Outcome of a renewal that published and stored the renewed session.
final class AuthRenewalSucceeded extends AuthRenewalOutcome {
  /// Creates a succeeded outcome.
  ///
  /// Parameters:
  /// * [session] - The renewed session.
  const AuthRenewalSucceeded(this.session);

  /// Session the renewal published.
  final AuthSession session;
}

/// Outcome of a renewal with no session to renew, or whose answer came after
/// the session ended, and was discarded.
final class AuthRenewalDiscarded extends AuthRenewalOutcome {
  /// Creates a discarded outcome.
  const AuthRenewalDiscarded();
}

/// Outcome of a renewal the backend refused, which ended the session.
final class AuthRenewalRejected extends AuthRenewalOutcome {
  /// Creates a rejected outcome.
  const AuthRenewalRejected();
}

/// Outcome of a renewal that couldn't reach the backend, or that the
/// backend failed; the session stays.
final class AuthRenewalUnavailable extends AuthRenewalOutcome {
  /// Creates an unavailable outcome.
  ///
  /// Parameters:
  /// * [exception] - Why the renewal didn't happen.
  const AuthRenewalUnavailable(this.exception);

  /// Exception that says why the renewal didn't happen.
  final AuthException exception;
}

/// Use case that renews the session's tokens with its refresh token.
///
/// One renewal runs at a time: a call while one runs gets the same outcome.
/// An answer that comes after the session ended is discarded, nothing is
/// stored, and its tokens are revoked without waiting.
final class AuthRenewTokensUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `keeper` - The keeper that holds and publishes the session.
  /// * `repository` - The repository that renews, stores, and revokes.
  /// * `endSession` - Ends the session when the backend refuses it.
  AuthRenewTokensUseCase({
    required this._keeper,
    required this._repository,
    required this._endSession,
  });

  final AuthSessionKeeper _keeper;
  final AuthSessionRepository _repository;
  final AuthEndSessionUseCase _endSession;
  Future<AuthRenewalOutcome>? _inFlight;

  /// Renews the current session's tokens, or joins the renewal in flight.
  ///
  /// Returns the [AuthRenewalOutcome]. Never throws.
  Future<AuthRenewalOutcome> call() =>
      _inFlight ??= _renew().whenComplete(() => _inFlight = null);

  Future<AuthRenewalOutcome> _renew() async {
    final session = _keeper.current;
    if (session == null) return const AuthRenewalDiscarded();
    final epoch = _keeper.epoch;
    final answer = await _repository.renew(session);
    if (_keeper.epoch != epoch) {
      if (answer case Ok(value: final discarded)) {
        unawaited(_repository.revoke(discarded.tokens));
      }
      _keeper.record(const AuthLateRenewalDiscardedEvent());
      return const AuthRenewalDiscarded();
    }
    switch (answer) {
      case Ok(value: final renewed)
          when renewed.identity.userId != session.identity.userId:
        await _endSession(AuthSessionEndReason.rejected);
        return const AuthRenewalRejected();
      case Ok(value: final renewed):
        final rotated =
            renewed.tokens.refreshToken != session.tokens.refreshToken;
        _keeper.update(renewed, refreshTokenRotated: rotated);
        await _repository.save(renewed);
        return AuthRenewalSucceeded(renewed);
      case Err(:final exception)
          when exception.type == AuthExceptionType.unreachable ||
              exception.type == AuthExceptionType.backendError:
        return AuthRenewalUnavailable(exception);
      case Err():
        await _endSession(AuthSessionEndReason.rejected);
        return const AuthRenewalRejected();
    }
  }
}
