import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import '../auth_session_keeper.dart';
import '../entities/auth_credentials.dart';
import '../events/auth_session_event.dart';
import '../repositories/auth_session_repository.dart';

/// Use case that signs the user in with a username and a password.
///
/// On success it stores the session, then publishes it; on failure the user
/// stays signed out and the outcome is reported without any value.
final class AuthSignInUseCase {
  /// Creates the use case.
  ///
  /// Parameters:
  /// * `keeper` - The keeper that holds and publishes the session.
  /// * `repository` - The repository that signs in and stores the session.
  const AuthSignInUseCase({required this._keeper, required this._repository});

  final AuthSessionKeeper _keeper;
  final AuthSessionRepository _repository;

  /// Signs in with [credentials].
  ///
  /// Parameters:
  /// * [credentials] - The trimmed username and the password, as typed.
  ///
  /// Returns an [Ok] once the session is published as [Authenticated], or an
  /// [Err] with the [AuthException] that says why not, after reporting an
  /// [AuthSignInExceptionEvent]. A session that can't be stored still signs
  /// the user in for this run: the repository warns and reports it. Never
  /// throws.
  Future<Result<void, AuthException>> call(AuthCredentials credentials) async {
    final result = await _repository.signIn(credentials);
    switch (result) {
      case Ok(value: final session):
        await _repository.save(session);
        _keeper.begin(session);
        return const Ok(null);
      case Err(:final exception):
        _keeper.record(AuthSignInExceptionEvent(exception.type));
        return Err(exception);
    }
  }
}
