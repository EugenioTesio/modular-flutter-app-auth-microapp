import '../auth_session_keeper.dart';
import '../entities/auth_session_end_reason.dart';
import 'end_session.dart';

/// Use case that ends the session when its refresh token has expired.
///
/// A host runs it on every return to the foreground. It never renews and
/// never navigates: Core's guard moves the user to sign-in.
final class AuthCheckExpiryUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `keeper` - The keeper that holds the current session.
  /// * `endSession` - Ends the session, with its stored value.
  /// * `now` - The current time.
  const AuthCheckExpiryUseCase({
    required this._keeper,
    required this._endSession,
    required this._now,
  });

  final AuthSessionKeeper _keeper;
  final AuthEndSessionUseCase _endSession;
  final DateTime Function() _now;

  /// Waits for the current restore, then ends the session with reason
  /// [AuthSessionEndReason.expired] if its refresh token has expired.
  ///
  /// Signed out, or with a refresh token that's still valid, nothing changes
  /// and nothing is published. Never throws.
  Future<void> call() async {
    await _keeper.restored;
    final session = _keeper.current;
    if (session == null) return;
    final now = _now().toUtc();
    if (!session.tokens.isRefreshTokenExpiredAt(now)) return;
    await _endSession(AuthSessionEndReason.expired);
  }
}
