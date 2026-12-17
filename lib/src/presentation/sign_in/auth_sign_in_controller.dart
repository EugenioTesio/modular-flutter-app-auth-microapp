import 'package:foundations/foundations.dart';

import '../../domain/entities/auth_credentials.dart';
import '../../exceptions/auth_exception.dart';
import 'auth_sign_in_form_state.dart';

/// Controller that validates the sign-in form, sends the credentials, and
/// keeps the form's state.
///
/// It never navigates: Core's guard leaves the sign-in route once the
/// session is published.
final class AuthSignInController {
  /// Creates the controller.
  ///
  /// Parameters:
  /// * `store` - The form's state store.
  /// * `signIn` - Sends the credentials, and answers with the outcome.
  AuthSignInController({required this._store, required this._signIn});

  final StateStore<AuthSignInFormState> _store;
  final Future<Result<void, AuthException>> Function(AuthCredentials) _signIn;

  /// Validates and sends the form.
  ///
  /// Parameters:
  /// * [username] - The username as typed; it is sent trimmed.
  /// * [password] - The password as typed.
  ///
  /// Returns the exception type of a sign-in that didn't succeed, or `null`
  /// when it succeeded, when a field was empty, or while a sign-in is
  /// already in flight, in which case nothing is sent. Never throws.
  Future<AuthExceptionType?> submit({
    required String username,
    required String password,
  }) async {
    if (_store.isClosed || _store.value.isSubmitting) return null;
    final trimmed = username.trim();
    final usernameError = trimmed.isEmpty
        ? AuthSignInFieldError.required
        : null;
    final passwordError = password.isEmpty
        ? AuthSignInFieldError.required
        : null;
    if (usernameError != null || passwordError != null) {
      _store.update(
        (state) => state.copyWith(
          usernameError: usernameError,
          passwordError: passwordError,
        ),
      );
      return null;
    }
    _store.update(
      (state) => state.copyWith(
        usernameError: null,
        passwordError: null,
        outcome: null,
        isSubmitting: true,
      ),
    );
    final credentials = AuthCredentials(username: trimmed, password: password);
    final AuthExceptionType? outcome;
    try {
      final result = await _signIn(credentials);
      outcome = switch (result) {
        Ok() => null,
        Err(:final exception) => exception.type,
      };
    } on Object {
      return _finish(AuthExceptionType.backendError);
    }
    return _finish(outcome);
  }

  AuthExceptionType? _finish(AuthExceptionType? outcome) {
    if (!_store.isClosed) {
      _store.update(
        (state) => state.copyWith(outcome: outcome, isSubmitting: false),
      );
    }
    return outcome;
  }

  /// Shows the password if it's hidden, or hides it if it shows.
  void togglePasswordVisibility() {
    if (_store.isClosed) return;
    _store.update(
      (state) => state.copyWith(isPasswordVisible: !state.isPasswordVisible),
    );
  }

  /// Clears the message of [field], after the user changed it.
  ///
  /// Parameters:
  /// * [field] - The field that changed.
  void clearFieldError(AuthSignInField field) {
    if (_store.isClosed) return;
    _store.update(
      (state) => switch (field) {
        AuthSignInField.username => state.copyWith(usernameError: null),
        AuthSignInField.password => state.copyWith(passwordError: null),
      },
    );
  }
}
