/// @docImport '../data_sources/auth_demo_remote_data_source.dart';
/// @docImport 'package:foundations/foundations.dart';
/// @docImport 'auth_token_model.dart';
library;

/// Model of the user a backend signed in, as a data source reads it.
///
/// Use this to carry the user inside an [AuthTokenModel], and to read it from
/// or write it to JSON.
///
/// This is **not** [UserIdentity], the entity the rest of the app sees: the
/// auth micro app's repository turns this model into one, so a data source
/// never builds entities.
///
/// Built-in: [AuthDemoRemoteDataSource] answers each sign-in with its
/// account's user, and each renewal with none.
///
/// Rules:
/// * [userId] is opaque, stable, and never empty: never an email address or
///   a phone number.
/// * It keeps no phone number and no custom properties.
/// * Its description says only which values are present, never a name or an
///   email.
///
/// JSON shape:
/// ```json
/// {"user_id": "u-1f6c0a2e", "display_name": "Ada", "email": "ada@example.com"}
/// ```
///
/// Usage from a data source:
/// ```dart
/// final user = AuthUserModel.fromJson(body['user'] as Map<String, Object?>);
/// ```
final class AuthUserModel {
  /// Creates a user model.
  ///
  /// Parameters:
  /// * [userId] - The opaque, stable user id.
  /// * [displayName] - Optional name to show; defaults to `null`.
  /// * [email] - Optional email address; defaults to `null`.
  const AuthUserModel({required this.userId, this.displayName, this.email});

  /// Creates a user model from a JSON object.
  ///
  /// Parameters:
  /// * [json] - An object with `user_id`, and optionally `display_name` and
  ///   `email`.
  ///
  /// Throws a [FormatException] that names the field when `user_id` is
  /// missing, empty, or not a string, or when `display_name` or `email` is
  /// not a string. The message never holds a value.
  factory AuthUserModel.fromJson(Map<String, Object?> json) => AuthUserModel(
    userId: switch (json['user_id']) {
      final String value when value.isNotEmpty => value,
      _ => throw const FormatException(
        'AuthUserModel: user_id is missing, empty, or not a string',
      ),
    },
    displayName: switch (json['display_name']) {
      final String? value => value,
      _ => throw const FormatException(
        'AuthUserModel: display_name is not a string',
      ),
    },
    email: switch (json['email']) {
      final String? value => value,
      _ => throw const FormatException('AuthUserModel: email is not a string'),
    },
  );

  /// Opaque, stable id of the user.
  final String userId;

  /// Optional name to show; `null` when the backend gave none.
  final String? displayName;

  /// Optional email address; `null` when the backend gave none.
  final String? email;

  /// Returns the JSON object of this user, leaving out absent values.
  Map<String, Object?> toJson() => {
    'user_id': userId,
    'display_name': ?displayName,
    'email': ?email,
  };

  /// Returns a description that says only which values are present.
  @override
  String toString() =>
      'AuthUserModel(userId: present, '
      'displayName: ${displayName == null ? 'absent' : 'present'}, '
      'email: ${email == null ? 'absent' : 'present'})';
}
