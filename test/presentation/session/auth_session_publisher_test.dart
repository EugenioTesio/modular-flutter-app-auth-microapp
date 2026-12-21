// Feature: Session stream
import 'dart:async';

import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/presentation/session/auth_session_publisher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../../support/auth_test_sessions.dart';
import '../../support/auth_test_state_adapters.dart';
import '../../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();

  for (final MapEntry(key: name, value: adapter)
      in AuthTestStateAdapters.all.entries) {
    group('Given the $name state adapter', () {
      late AuthSessionKeeper keeper;
      late AuthSessionPublisher publisher;

      setUp(() {
        keeper = AuthSessionKeeper()..createSessionState(adapter);
        publisher = AuthSessionPublisher(keeper: keeper);
      });

      group('Given a publisher whose keeper has not restored yet', () {
        test('When a listener comes before the restore, '
            'Then the restored state is its first event', () async {
          // Given
          final states = <SessionState>[];
          publisher.stream.listen(states.add);
          await pumpEventQueue();
          final before = List.of(states);
          final session = AuthTestSessions.ada(now: clock.now());
          // When
          keeper.completeRestore(session);
          await pumpEventQueue();
          // Then
          expect(before, isEmpty);
          expect(states, [Authenticated(session.identity)]);
        });

        test('When the restore finds no session, '
            'Then Unauthenticated is the first event', () async {
          // Given
          final states = <SessionState>[];
          publisher.stream.listen(states.add);
          // When
          keeper.completeRestore(null);
          await pumpEventQueue();
          // Then
          expect(states, [const Unauthenticated()]);
        });
      });

      group('Given a restored, signed-out keeper and a listener', () {
        late List<SessionState> states;
        late StreamSubscription<SessionState> subscription;
        setUp(() async {
          keeper.completeRestore(null);
          states = [];
          subscription = publisher.stream.listen(states.add);
          await pumpEventQueue();
        });

        test('When the user signs in, out, and in again, '
            'Then one state per change follows the first one', () async {
          // Given
          final ada = AuthTestSessions.ada(now: clock.now());
          final grace = AuthTestSessions.grace(now: clock.now());
          // When
          keeper.begin(ada);
          keeper.detach();
          keeper.publishEnded(AuthSessionEndReason.signedOut);
          keeper.begin(grace);
          await pumpEventQueue();
          // Then
          expect(states, [
            const Unauthenticated(),
            Authenticated(ada.identity),
            const Unauthenticated(),
            Authenticated(grace.identity),
          ]);
        });

        test('When a state equal to the last one is published, '
            'Then no duplicate follows', () async {
          // Given
          // When
          keeper.publishEnded(AuthSessionEndReason.expired);
          await pumpEventQueue();
          // Then
          expect(states, [const Unauthenticated()]);
        });

        test('When the keeper is reset and restored again, '
            'Then the stream adds no error and does not close', () async {
          // Given
          Object? error;
          var done = false;
          final other = publisher.stream.listen(
            null,
            onError: (Object e) => error = e,
            onDone: () => done = true,
          );
          // When
          keeper.resetRestore();
          keeper.completeRestore(null);
          keeper.begin(AuthTestSessions.ada(now: clock.now()));
          await pumpEventQueue();
          // Then
          expect(error, isNull);
          expect(done, isFalse);
          await other.cancel();
          await subscription.cancel();
        });

        test('When a second listener comes while the first listens, '
            'Then both get the current state, then the same changes', () async {
          // Given
          final second = <SessionState>[];
          publisher.stream.listen(second.add);
          await pumpEventQueue();
          final ada = AuthTestSessions.ada(now: clock.now());
          // When
          keeper.begin(ada);
          await pumpEventQueue();
          // Then
          expect(states, [
            const Unauthenticated(),
            Authenticated(ada.identity),
          ]);
          expect(second, [
            const Unauthenticated(),
            Authenticated(ada.identity),
          ]);
        });
      });

      group(
        'Given a listener that cancelled after a reset, as Core retries',
        () {
          test('When a new listener comes and the next restore completes, '
              'Then it first gets the current state', () async {
            // Given
            final ada = AuthTestSessions.ada(now: clock.now());
            keeper.completeRestore(ada);
            final first = publisher.stream.listen(null);
            await pumpEventQueue();
            await first.cancel();
            keeper.resetRestore();
            final states = <SessionState>[];
            publisher.stream.listen(states.add);
            await pumpEventQueue();
            final beforeRestore = List.of(states);
            // When
            keeper.completeRestore(ada);
            await pumpEventQueue();
            // Then
            expect(beforeRestore, isEmpty);
            expect(states, [Authenticated(ada.identity)]);
          });

          test('When a listener cancels before the restore completes, '
              'Then it never gets an event', () async {
            // Given
            final states = <SessionState>[];
            final subscription = publisher.stream.listen(states.add);
            // When
            await subscription.cancel();
            keeper.completeRestore(null);
            keeper.begin(AuthTestSessions.ada(now: clock.now()));
            await pumpEventQueue();
            // Then
            expect(states, isEmpty);
          });
        },
      );

      group('Given the published states', () {
        test('When they are printed, Then no token shows', () async {
          // Given
          final ada = AuthTestSessions.ada(now: clock.now());
          keeper.completeRestore(ada);
          // When
          final state = await publisher.stream.first;
          // Then
          expect(state.toString(), isNot(contains(ada.tokens.accessToken)));
          expect(state.toString(), isNot(contains(ada.tokens.refreshToken)));
          expect(
            (state as Authenticated).identity,
            const UserIdentity(
              userId: 'u-1f6c0a2e',
              displayName: 'Ada Demo',
              email: 'ada@example.com',
            ),
          );
        });
      });
    });
  }
}
