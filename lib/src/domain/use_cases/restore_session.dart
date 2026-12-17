import '../auth_session_keeper.dart';
import '../repositories/auth_session_repository.dart';

/// Use case that restores the stored session at startup.
///
/// It reads the secure store only, and never calls the backend, so the first
/// state is ready quickly.
final class AuthRestoreSessionUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `keeper` - The keeper to complete the restore on.
  /// * `repository` - The repository that reads the stored session.
  const AuthRestoreSessionUseCase({
    required this._keeper,
    required this._repository,
  });

  final AuthSessionKeeper _keeper;
  final AuthSessionRepository _repository;

  /// Restores the session, and completes the keeper's restore with it.
  ///
  /// Never throws: a stored session that can't be used is discarded, and the
  /// user starts signed out.
  Future<void> call() async {
    final session = await _repository.restore();
    _keeper.completeRestore(session);
  }
}
