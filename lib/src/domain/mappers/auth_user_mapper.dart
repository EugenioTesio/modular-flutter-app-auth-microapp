import 'package:foundations/foundations.dart';

import '../../data/models/auth_user_model.dart';

/// Mapper that converts between [AuthUserModel] and the [UserIdentity]
/// entity.
///
/// Use this wherever a user crosses between the data layer and the rest of
/// the auth micro app, so neither the model nor the entity knows the other.
///
/// The model keeps only the id, the display name, and the email: a phone
/// number or custom properties on the entity are dropped.
abstract final class AuthUserMapper {
  /// Returns the entity the rest of the app sees.
  ///
  /// Parameters:
  /// * [model] - The user a data source read.
  static UserIdentity toEntity(AuthUserModel model) => UserIdentity(
    userId: model.userId,
    displayName: model.displayName,
    email: model.email,
  );

  /// Returns the model of the entity, without its phone number or custom
  /// properties.
  ///
  /// Parameters:
  /// * [identity] - The signed-in user.
  static AuthUserModel fromEntity(UserIdentity identity) => AuthUserModel(
    userId: identity.userId,
    displayName: identity.displayName,
    email: identity.email,
  );
}
