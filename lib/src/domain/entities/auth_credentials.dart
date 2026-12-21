import 'package:foundations/foundations.dart';

/// Value that holds what the user typed to sign in.
///
/// Use this to pass a sign-in attempt from the screen to the sign-in use
/// case. It is dropped when the answer arrives.
///
/// Its description says only that both values are present, so printing it
/// never leaks the username or the password.
final class AuthCredentials extends Equatable {
  /// Creates credentials.
  ///
  /// Parameters:
  /// * [username] - The username, already trimmed of spaces around it.
  /// * [password] - The password, as typed.
  const AuthCredentials({required this.username, required this.password});

  /// Username, trimmed of spaces before and after.
  final String username;

  /// Password, as typed. Never trimmed, stored, or logged.
  final String password;

  /// Returns a copy with another username or password.
  ///
  /// Parameters:
  /// * [username] - Optional new username; `null` keeps this one.
  /// * [password] - Optional new password; `null` keeps this one.
  AuthCredentials copyWith({String? username, String? password}) =>
      AuthCredentials(
        username: username ?? this.username,
        password: password ?? this.password,
      );

  @override
  List<Object?> get props => [username, password];

  /// Returns a description that says only that both values are present.
  @override
  String toString() => 'AuthCredentials(username: present, password: present)';
}
