import '../../domain/entities/auth_session_end_reason.dart';

/// Names and property values of the auth micro app's analytics events.
///
/// No event carries a username, a password, or a token.
abstract final class AuthAnalyticsEvents {
  /// Event recorded when a sign-in published the signed-in state.
  static const String signInSucceeded = 'auth_sign_in_succeeded';

  /// Event recorded when a sign-in answered with an exception; its
  /// `exception_type` property names the type.
  static const String signInFailed = 'auth_sign_in_failed';

  /// Event recorded when the session ended; its `reason` property is
  /// `signed_out`, `expired`, or `rejected`.
  static const String sessionEnded = 'auth_session_ended';

  /// Returns the `reason` property value for an end reason.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended.
  static String reasonOf(AuthSessionEndReason reason) => switch (reason) {
    AuthSessionEndReason.signedOut => 'signed_out',
    AuthSessionEndReason.expired => 'expired',
    AuthSessionEndReason.rejected => 'rejected',
  };
}
