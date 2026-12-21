import 'package:foundations/foundations.dart';

import 'auth_tokens.dart';

/// Value that holds a signed-in session: its tokens and who it belongs to.
///
/// Use this to keep, store, and renew the session.
///
/// The identity keeps only [UserIdentity.userId], [UserIdentity.displayName],
/// and [UserIdentity.email]: the constructor drops the phone number and the
/// custom properties. Its description says only what is present.
final class AuthSession extends Equatable {
  /// Creates a session.
  ///
  /// Parameters:
  /// * [tokens] - The session's tokens.
  /// * [identity] - Who signed in; only its id, display name, and email are
  ///   kept.
  AuthSession({required this.tokens, required UserIdentity identity})
    : identity = UserIdentity(
        userId: identity.userId,
        displayName: identity.displayName,
        email: identity.email,
      );

  /// Tokens of the session.
  final AuthTokens tokens;

  /// User the session belongs to, with only an id, a display name, and an
  /// email.
  final UserIdentity identity;

  /// Returns a copy with other tokens or another identity.
  ///
  /// Parameters:
  /// * [tokens] - Optional new tokens; `null` keeps these.
  /// * [identity] - Optional new identity; `null` keeps this one.
  AuthSession copyWith({AuthTokens? tokens, UserIdentity? identity}) =>
      AuthSession(
        tokens: tokens ?? this.tokens,
        identity: identity ?? this.identity,
      );

  @override
  List<Object?> get props => [tokens, identity];

  /// Returns a description that says only that the tokens and the identity
  /// are present.
  @override
  String toString() => 'AuthSession(tokens: present, identity: present)';
}
