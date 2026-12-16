/// Reason a session ended.
enum AuthSessionEndReason {
  /// The user signed out.
  signedOut,

  /// The refresh token's expiry passed.
  expired,

  /// The backend rejected a renewal, or answered it for another user.
  rejected,
}
