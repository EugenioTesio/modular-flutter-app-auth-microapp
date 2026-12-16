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
///   state held in the keeper's session state store, then one state per change
///   of that store.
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
    void Function()? stopListening;
    var cancelled = false;
    controller.onCancel = () {
      cancelled = true;
      stopListening?.call();
    };
    unawaited(
      _keeper.restored.then((_) {
        if (cancelled) return;
        final sessionState = _keeper.sessionState;
        controller.add(sessionState.value);
        stopListening = sessionState.listen(
          (_, current) => controller.add(current),
        );
      }),
    );
  });
}
