import 'dart:async';

import 'package:foundations/foundations.dart';

import 'entities/auth_session.dart';
import 'entities/auth_session_end_reason.dart';
import 'events/auth_session_event.dart';

/// Holder of the session in memory, for the whole life of the auth micro app.
///
/// Use this to read the current session, and to publish each change of it.
/// The use cases change it; the publisher and the telemetry listen to it.
///
/// This is **not** one `switchable_state` store. It splits the session in two:
/// * The tokens and the [epoch] stay plain private fields, in [current]. A
///   store would show them to every `StateObserver` of the host's scope, and,
///   with the Cubit adapter, to the global `Bloc.observer`.
/// * The published [SessionState], which holds the identity and no token, is
///   [sessionState]: a store made with the host's adapter, which the keeper
///   owns for its whole life.
///
/// The keeper exists before Core starts, because hosts read the auth micro
/// app's stream and interceptor while building their configuration. The
/// host's adapter comes later, from `Injector.I`, so the auth micro app's
/// `initialize` gives it to [createSessionState] before the restore.
///
/// Rules:
/// * [epoch] starts at 0 and rises on every sign-in and every end of session.
///   A renewal counts only under the epoch it started in.
/// * A state equal to the one held in [sessionState] is never published
///   again.
/// * [sessionState] and [events] never close.
/// * Everything that reads [sessionState] waits for [restored] first.
final class AuthSessionKeeper {
  /// Creates a keeper that holds no session, has no [sessionState] yet, and
  /// hasn't restored.
  AuthSessionKeeper();

  StateStore<SessionState>? _sessionState;

  /// Store of the published session state, `Unauthenticated()` until the
  /// restore completes. Never closed.
  ///
  /// Only the keeper writes it. Read its value, `watch` or `select` it in a
  /// widget, or `listen` to it. Depending on the adapter, a listener runs
  /// inside the write or shortly after it.
  ///
  /// Throws a [StateError] before [createSessionState].
  StateStore<SessionState> get sessionState =>
      _sessionState ??
      (throw StateError('AuthSessionKeeper: createSessionState comes first'));

  /// Creates [sessionState] with the host's adapter, the first time only.
  ///
  /// Parameters:
  /// * [stateAdapter] - The host's state adapter, which the auth micro app's
  ///   `initialize` reads from `Injector.I`.
  ///
  /// A later call, from a later `initialize`, keeps the first store, so its
  /// listeners stay.
  void createSessionState(StateAdapter stateAdapter) {
    _sessionState ??= stateAdapter.create<SessionState>(
      const Unauthenticated(),
    );
  }

  final StreamController<AuthSessionEvent> _events =
      StreamController.broadcast();
  Completer<void> _restored = Completer<void>();
  AuthSession? _current;
  int _epoch = 0;

  /// Optional session held now, with its tokens; `null` when signed out.
  AuthSession? get current => _current;

  /// Counter that rises on every sign-in and every end of session.
  int get epoch => _epoch;

  /// Future that completes once the session has been restored.
  ///
  /// Read it at call time: [resetRestore] replaces it.
  Future<void> get restored => _restored.future;

  /// Whether the current restore has completed.
  bool get isRestored => _restored.isCompleted;

  /// Stream of the events reported for the logs and the analytics. Never
  /// closed.
  Stream<AuthSessionEvent> get events => _events.stream;

  /// Completes the restore with the session read at startup.
  ///
  /// Parameters:
  /// * [session] - The restored session, or `null` when signed out.
  ///
  /// Sets [current], writes its state into [sessionState], completes
  /// [restored], and reports an [AuthSessionRestoredEvent]. The publisher
  /// listens only after [restored] completes, so it starts from that state.
  void completeRestore(AuthSession? session) {
    _current = session;
    sessionState.replace(_stateOf(session));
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
    sessionState.replace(_stateOf(session));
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
    sessionState.replace(_stateOf(session));
    record(AuthTokensRenewedEvent(refreshTokenRotated: refreshTokenRotated));
  }

  /// Detaches the session, the first step of ending it.
  ///
  /// Returns the ended session, or `null` when already signed out, in which
  /// case nothing changes. Otherwise raises [epoch] and clears [current],
  /// without publishing: [sessionState] keeps [Authenticated] until
  /// [publishEnded].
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
    sessionState.replace(const Unauthenticated());
    record(AuthSessionEndedEvent(reason));
  }

  /// Reports an event for the logs and the analytics.
  ///
  /// Parameters:
  /// * [event] - The event to report.
  void record(AuthSessionEvent event) => _events.add(event);

  static SessionState _stateOf(AuthSession? session) => switch (session) {
    final session? => Authenticated(session.identity),
    null => const Unauthenticated(),
  };
}
