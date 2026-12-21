import 'dart:async';

import '../entities/auth_session_end_reason.dart';
import '../repositories/auth_session_repository.dart';
import 'end_session.dart';

/// Use case that signs the user out.
///
/// The session ends on the device first; only then are its tokens revoked,
/// without waiting, so a backend that doesn't answer never delays the
/// sign-out. One sign-out runs at a time: a call while one runs shares it.
final class AuthSignOutUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `repository` - The repository that revokes the tokens.
  /// * `endSession` - Ends the session on the device.
  AuthSignOutUseCase({required this._repository, required this._endSession});

  final AuthSessionRepository _repository;
  final AuthEndSessionUseCase _endSession;
  Future<void>? _inFlight;

  /// Signs the user out, or joins the sign-out in flight.
  ///
  /// Returns once the signed-out state is published, without waiting for the
  /// revocation. Signed out already, nothing happens. Never throws: the
  /// repository warns about a delete or a revocation that doesn't succeed.
  Future<void> call() =>
      _inFlight ??= _signOut().whenComplete(() => _inFlight = null);

  Future<void> _signOut() async {
    final ended = await _endSession(AuthSessionEndReason.signedOut);
    if (ended == null) return;
    unawaited(_repository.revoke(ended.tokens));
  }
}
