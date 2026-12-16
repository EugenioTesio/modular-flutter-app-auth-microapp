import 'dart:async';

import 'package:foundations/foundations.dart';

import 'entities/auth_session.dart';
import 'entities/auth_session_end_reason.dart';
import 'entities/auth_session_event.dart';

/// Holder of the session in memory, for the whole life of the auth micro app.
///
/// Use this to read the current session, and to publish each change of it.
/// The use cases change it; the publisher and the telemetry listen to it.
///
/// Rules:
/// * [epoch] starts at 0 and rises on every sign-in and every end of session.
///   A renewal counts only under the epoch it started in.
/// * A state equal to the last one published is never published again.
/// * [changes] and [events] never close.
final class AuthSessionKeeper {
  /// Creates a keeper that holds no session and hasn't restored yet.
  AuthSessionKeeper();

  final StreamController<SessionState> _changes = StreamController.broadcast();
  final StreamController<AuthSessionEvent> _events =
      StreamController.broadcast();
  Completer<void> _restored = Completer<void>();
  SessionState? _lastPublished;
  AuthSession? _current;
  int _epoch = 0;

  /// Optional session held now; `null` when signed out.
  AuthSession? get current => _current;

  /// Counter that rises on every sign-in and every end of session.
  int get epoch => _epoch;

  /// Future that completes once the session has been restored.
  ///
  /// Read it at call time: [resetRestore] replaces it.
  Future<void> get restored => _restored.future;

  /// Whether the current restore has completed.
  bool get isRestored => _restored.isCompleted;

  /// Stream of the published session states, one per change. Never closed.
  Stream<SessionState> get changes => _changes.stream;

  /// Stream of the events reported for the logs and the analytics. Never
  /// closed.
  Stream<AuthSessionEvent> get events => _events.stream;

  /// Session state that matches [current].
  SessionState get currentState => switch (_current) {
    final session? => Authenticated(session.identity),
    null => const Unauthenticated(),
  };

  /// Completes the restore with the session read at startup.
  ///
  /// Parameters:
  /// * [session] - The restored session, or `null` when signed out.
  ///
  /// Sets [current] and the last published state, completes [restored], and
  /// reports an [AuthSessionRestoredEvent]. Publishes nothing: each listener
  /// gets the current state when it starts.
  void completeRestore(AuthSession? session) {
    _current = session;
    _lastPublished = currentState;
    if (!_restored.isCompleted) _restored.complete();
    record(AuthSessionRestoredEvent(signedIn: session != null));
  }

  /// Replaces [restored] with a new, uncompleted future, as `dispose` needs.
  void resetRestore() {
    if (_restored.isCompleted) _restored = Completer<void>();
  }

  /// Begins a session after a sign-in.
  ///
  /// Parameters:
  /// * [session] - The new session.
  ///
  /// Raises [epoch], publishes [Authenticated], and reports an
  /// [AuthSignedInEvent].
  void begin(AuthSession session) {
    _epoch++;
    _current = session;
    _publish(currentState);
    record(const AuthSignedInEvent());
  }

  /// Replaces the session after a renewal.
  ///
  /// Parameters:
  /// * [session] - The renewed session.
  /// * [refreshTokenRotated] - Whether a new refresh token came with it.
  ///
  /// Publishes only when the identity changed, and reports an
  /// [AuthTokensRenewedEvent].
  void update(AuthSession session, {required bool refreshTokenRotated}) {
    _current = session;
    _publish(currentState);
    record(AuthTokensRenewedEvent(refreshTokenRotated: refreshTokenRotated));
  }

  /// Detaches the session, the first step of ending it.
  ///
  /// Returns the ended session, or `null` when already signed out, in which
  /// case nothing changes. Otherwise raises [epoch] and clears [current],
  /// without publishing.
  AuthSession? detach() {
    final ended = _current;
    if (ended == null) return null;
    _epoch++;
    _current = null;
    return ended;
  }

  /// Publishes the end of the session, the second step of ending it.
  ///
  /// Parameters:
  /// * [reason] - Why the session ended.
  ///
  /// Publishes [Unauthenticated], then reports an [AuthSessionEndedEvent].
  void publishEnded(AuthSessionEndReason reason) {
    _publish(const Unauthenticated());
    record(AuthSessionEndedEvent(reason));
  }

  /// Reports an event for the logs and the analytics.
  ///
  /// Parameters:
  /// * [event] - The event to report.
  void record(AuthSessionEvent event) => _events.add(event);

  void _publish(SessionState state) {
    if (state == _lastPublished) return;
    _lastPublished = state;
    _changes.add(state);
  }
}
