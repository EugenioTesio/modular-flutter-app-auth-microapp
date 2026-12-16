import '../../exceptions/auth_exception.dart';
import '../entities/auth_session_end_reason.dart';

/// Event that the session keeper and the use cases report, for the logs and
/// the analytics.
///
/// This is **not** an entity: it is a report of something that happened, so
/// it has no copy. Two events of the same type with the same values are
/// equal.
///
/// No event holds a username, a password, or a token, so its description may
/// list its values.
sealed class AuthSessionEvent {
  /// Creates an event.
  const AuthSessionEvent();
}

/// Event reported when the stored session has been read at startup.
final class AuthSessionRestoredEvent extends AuthSessionEvent {
  /// Creates a restored event.
  ///
  /// Parameters:
  /// * [signedIn] - Whether a session was restored.
  const AuthSessionRestoredEvent({required this.signedIn});

  /// Whether a session was restored.
  final bool signedIn;

  @override
  bool operator ==(Object other) =>
      other is AuthSessionRestoredEvent && other.signedIn == signedIn;

  @override
  int get hashCode => Object.hash(AuthSessionRestoredEvent, signedIn);

  @override
  String toString() => 'AuthSessionRestoredEvent(signedIn: $signedIn)';
}

/// Event reported when a sign-in has published the signed-in state.
final class AuthSignedInEvent extends AuthSessionEvent {
  /// Creates a signed-in event.
  const AuthSignedInEvent();

  @override
  bool operator ==(Object other) => other is AuthSignedInEvent;

  @override
  int get hashCode => (AuthSignedInEvent).hashCode;

  @override
  String toString() => 'AuthSignedInEvent()';
}

/// Event reported when a sign-in answered with an exception.
final class AuthSignInExceptionEvent extends AuthSessionEvent {
  /// Creates a sign-in exception event.
  ///
  /// Parameters:
  /// * [type] - The type of the exception.
  const AuthSignInExceptionEvent(this.type);

  /// Type of the exception the sign-in answered with.
  final AuthExceptionType type;

  @override
  bool operator ==(Object other) =>
      other is AuthSignInExceptionEvent && other.type == type;

  @override
  int get hashCode => Object.hash(AuthSignInExceptionEvent, type);

  @override
  String toString() => 'AuthSignInExceptionEvent(${type.name})';
}

/// Event reported when a renewal replaced the tokens.
final class AuthTokensRenewedEvent extends AuthSessionEvent {
  /// Creates a renewed event.
  ///
  /// Parameters:
  /// * [refreshTokenRotated] - Whether a new refresh token came with it.
  const AuthTokensRenewedEvent({required this.refreshTokenRotated});

  /// Whether a new refresh token came with the renewal.
  final bool refreshTokenRotated;

  @override
  bool operator ==(Object other) =>
      other is AuthTokensRenewedEvent &&
      other.refreshTokenRotated == refreshTokenRotated;

  @override
  int get hashCode => Object.hash(AuthTokensRenewedEvent, refreshTokenRotated);

  @override
  String toString() =>
      'AuthTokensRenewedEvent(refreshTokenRotated: $refreshTokenRotated)';
}

/// Event reported when a renewal answered after its session had ended.
final class AuthLateRenewalDiscardedEvent extends AuthSessionEvent {
  /// Creates a late-renewal event.
  const AuthLateRenewalDiscardedEvent();

  @override
  bool operator ==(Object other) => other is AuthLateRenewalDiscardedEvent;

  @override
  int get hashCode => (AuthLateRenewalDiscardedEvent).hashCode;

  @override
  String toString() => 'AuthLateRenewalDiscardedEvent()';
}

/// Event reported when the session ended.
final class AuthSessionEndedEvent extends AuthSessionEvent {
  /// Creates a session-ended event.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended.
  const AuthSessionEndedEvent(this.reason);

  /// Reason the session ended.
  final AuthSessionEndReason reason;

  @override
  bool operator ==(Object other) =>
      other is AuthSessionEndedEvent && other.reason == reason;

  @override
  int get hashCode => Object.hash(AuthSessionEndedEvent, reason);

  @override
  String toString() => 'AuthSessionEndedEvent(${reason.name})';
}
