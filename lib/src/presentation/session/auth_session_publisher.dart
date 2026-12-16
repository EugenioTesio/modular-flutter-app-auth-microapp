import 'dart:async';

import 'package:foundations/foundations.dart';

import '../../domain/auth_session_keeper.dart';

/// Publisher of the session stream that a host passes to Core.
///
/// Use this to get the one [stream] the auth micro app exposes for its whole
/// life.
///
/// Rules:
/// * On each listen, it waits for the keeper's current restore, then adds the
///   current state, then one state per change.
/// * A listener that comes after the previous one cancelled, as Core's retry
///   does, first gets the current state.
/// * It never adds an error and never closes.
final class AuthSessionPublisher {
  /// Creates a publisher.
  ///
  /// Parameters:
  /// * `keeper` - The keeper whose states it publishes.
  AuthSessionPublisher({required this._keeper});

  final AuthSessionKeeper _keeper;

  /// Stream of session states, the same object for the publisher's life.
  late final Stream<SessionState> stream = Stream.multi((controller) {
    StreamSubscription<SessionState>? subscription;
    var cancelled = false;
    controller.onCancel = () {
      cancelled = true;
      return subscription?.cancel();
    };
    unawaited(
      _keeper.restored.then((_) {
        if (cancelled) return;
        controller.add(_keeper.currentState);
        subscription = _keeper.changes.listen(controller.add);
      }),
    );
  });
}
