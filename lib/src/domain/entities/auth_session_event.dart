import 'package:foundations/foundations.dart';

import '../../exceptions/auth_exception.dart';
import 'auth_session_end_reason.dart';

/// Event that the session keeper and the use cases report, for the logs and
/// the analytics.
///
/// No event holds a username, a password, or a token, so its description may
/// list its values.
sealed class AuthSessionEvent extends Equatable {
  /// Creates an event.
  const AuthSessionEvent();

  @override
  List<Object?> get props => const [];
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
  List<Object?> get props => [signedIn];
}

/// Event reported when a sign-in has published the signed-in state.
final class AuthSignedInEvent extends AuthSessionEvent {
  /// Creates a signed-in event.
  const AuthSignedInEvent();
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
  List<Object?> get props => [type];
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
  List<Object?> get props => [refreshTokenRotated];
}

/// Event reported when a renewal answered after its session had ended.
final class AuthLateRenewalDiscardedEvent extends AuthSessionEvent {
  /// Creates a late-renewal event.
  const AuthLateRenewalDiscardedEvent();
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
  List<Object?> get props => [reason];
}
