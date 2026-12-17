import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';

/// Declaration of the sign-in form's state, owned by the sign-in route's
/// `StateScope.group`, so it closes when the screen does.
final AppState<AuthSignInFormState> authSignInFormState =
    AppState<AuthSignInFormState>.grouped(
      AuthSignInFormState.new,
      debugName: 'authSignInFormState',
    );

/// Type of a sign-in field's message.
enum AuthSignInFieldError {
  /// The field was empty when the user submitted.
  required,
}

/// Field of the sign-in form.
enum AuthSignInField {
  /// The username field.
  username,

  /// The password field.
  password,
}

/// Value that holds the sign-in form's state: field messages, the last
/// outcome, progress, and the password's visibility.
///
/// It holds no text: the username and the password stay in the screen's
/// controllers.
final class AuthSignInFormState {
  /// Creates a sign-in form state.
  ///
  /// Parameters:
  /// * [usernameError] - Optional message type of the username field.
  /// * [passwordError] - Optional message type of the password field.
  /// * [outcome] - Optional exception type of the last attempt.
  /// * [isSubmitting] - Whether a sign-in is in flight; defaults to `false`.
  /// * [isPasswordVisible] - Whether the password shows; defaults to `false`.
  const AuthSignInFormState({
    this.usernameError,
    this.passwordError,
    this.outcome,
    this.isSubmitting = false,
    this.isPasswordVisible = false,
  });

  static const Object _unchanged = Object();

  /// Optional message type of the username field, set when the trimmed
  /// username was empty at the last submit.
  final AuthSignInFieldError? usernameError;

  /// Optional message type of the password field, set when the password was
  /// empty at the last submit.
  final AuthSignInFieldError? passwordError;

  /// Optional exception type of the last attempt, shown as a message.
  final AuthExceptionType? outcome;

  /// Whether a sign-in is in flight.
  final bool isSubmitting;

  /// Whether the password shows as typed.
  final bool isPasswordVisible;

  /// Returns a copy with the given fields replaced. Pass `null` to clear a
  /// nullable field.
  ///
  /// Parameters:
  /// * [usernameError] - Optional new message type of the username field.
  /// * [passwordError] - Optional new message type of the password field.
  /// * [outcome] - Optional new exception type of the last attempt.
  /// * [isSubmitting] - Optional new progress flag.
  /// * [isPasswordVisible] - Optional new visibility flag.
  AuthSignInFormState copyWith({
    Object? usernameError = _unchanged,
    Object? passwordError = _unchanged,
    Object? outcome = _unchanged,
    bool? isSubmitting,
    bool? isPasswordVisible,
  }) => AuthSignInFormState(
    usernameError: identical(usernameError, _unchanged)
        ? this.usernameError
        : usernameError as AuthSignInFieldError?,
    passwordError: identical(passwordError, _unchanged)
        ? this.passwordError
        : passwordError as AuthSignInFieldError?,
    outcome: identical(outcome, _unchanged)
        ? this.outcome
        : outcome as AuthExceptionType?,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    isPasswordVisible: isPasswordVisible ?? this.isPasswordVisible,
  );

  @override
  bool operator ==(Object other) =>
      other is AuthSignInFormState &&
      other.usernameError == usernameError &&
      other.passwordError == passwordError &&
      other.outcome == outcome &&
      other.isSubmitting == isSubmitting &&
      other.isPasswordVisible == isPasswordVisible;

  @override
  int get hashCode => Object.hash(
    usernameError,
    passwordError,
    outcome,
    isSubmitting,
    isPasswordVisible,
  );

  @override
  String toString() =>
      'AuthSignInFormState(usernameError: $usernameError, '
      'passwordError: $passwordError, outcome: $outcome, '
      'isSubmitting: $isSubmitting, isPasswordVisible: $isPasswordVisible)';
}
