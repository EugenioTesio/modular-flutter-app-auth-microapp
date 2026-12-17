import '../auth_session_keeper.dart';
import '../entities/auth_session.dart';
import '../entities/auth_session_end_reason.dart';
import '../repositories/auth_session_repository.dart';

/// Use case that ends the session on the device, for a sign-out, an expiry,
/// or a rejection.
///
/// The order is fixed: the epoch rises first, so a renewal in flight is
/// discarded; then the stored session is deleted; then the signed-out state
/// is published.
final class AuthEndSessionUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `keeper` - The keeper that holds the session.
  /// * `repository` - The repository that deletes the stored session.
  const AuthEndSessionUseCase({
    required this._keeper,
    required this._repository,
  });

  final AuthSessionKeeper _keeper;
  final AuthSessionRepository _repository;

  /// Ends the session on the device.
  ///
  /// Parameters:
  /// * [reason] - Why the session ends.
  ///
  /// Returns the ended session, or `null` when nobody was signed in, in which
  /// case nothing happens. Never throws.
  Future<AuthSession?> call(AuthSessionEndReason reason) async {
    final ended = _keeper.detach();
    if (ended == null) return null;
    await _repository.delete();
    _keeper.publishEnded(reason);
    return ended;
  }
}
