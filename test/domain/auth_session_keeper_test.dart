// Feature: Session keeper
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import '../support/auth_test_sessions.dart';
import '../support/auth_test_state_adapters.dart';
import '../support/controlled_clock.dart';

void main() {
  final clock = ControlledClock();

  group('Given a keeper without a session state store', () {
    test('When its session state is read, Then it throws a StateError', () {
      // Given
      final keeper = AuthSessionKeeper();
      // When
      // Then
      expect(() => keeper.sessionState, throwsStateError);
    });

    test('When the store is created twice, with two adapters, '
        'Then the first store stays, with its state and its listeners', () {
      // Given
      final keeper = AuthSessionKeeper()
        ..createSessionState(AuthTestStateAdapters.all['Riverpod']!);
      final first = keeper.sessionState;
      final states = <SessionState>[];
      first.listen((_, current) => states.add(current));
      final session = AuthTestSessions.ada(now: clock.now());
      // When
      keeper.createSessionState(AuthTestStateAdapters.all['Cubit']!);
      keeper.completeRestore(session);
      // Then
      expect(keeper.sessionState, same(first));
      expect(states, [Authenticated(session.identity)]);
    });
  });

  for (final MapEntry(key: name, value: adapter)
      in AuthTestStateAdapters.all.entries) {
    group('Given the $name state adapter', () {
      group('Given a new keeper', () {
        late AuthSessionKeeper keeper;
        setUp(() => keeper = AuthSessionKeeper()..createSessionState(adapter));

        test('When nothing happened, '
            'Then it holds no session, its epoch is 0, it is not restored, '
            'and its session state is Unauthenticated', () {
          // Given
          // When
          // Then
          expect(keeper.current, isNull);
          expect(keeper.epoch, 0);
          expect(keeper.isRestored, isFalse);
          expect(keeper.sessionState.value, const Unauthenticated());
        });

        test('When the restore completes with a session, '
            'Then the session is held, its state is in the store before '
            'restored completes, and a restored event is reported', () async {
          // Given
          final events = <AuthSessionEvent>[];
          keeper.events.listen(events.add);
          final session = AuthTestSessions.ada(now: clock.now());
          SessionState? stateWhenRestored;
          keeper.restored.then(
            (_) => stateWhenRestored = keeper.sessionState.value,
          );
          // When
          keeper.completeRestore(session);
          await keeper.restored;
          await pumpEventQueue();
          // Then
          expect(keeper.current, session);
          expect(stateWhenRestored, Authenticated(session.identity));
          expect(keeper.sessionState.value, Authenticated(session.identity));
          expect(events, [const AuthSessionRestoredEvent(signedIn: true)]);
        });

        test(
          'When the restore is reset after it completed, '
          'Then restored is a new future that waits for the next restore',
          () async {
            // Given
            keeper.completeRestore(null);
            // When
            keeper.resetRestore();
            // Then
            expect(keeper.isRestored, isFalse);
            var completed = false;
            keeper.restored.then((_) => completed = true);
            await pumpEventQueue();
            expect(completed, isFalse);
            keeper.completeRestore(null);
            await pumpEventQueue();
            expect(completed, isTrue);
          },
        );
      });

      group('Given a restored, signed-out keeper', () {
        late AuthSessionKeeper keeper;
        late List<SessionState> states;
        late List<AuthSessionEvent> events;
        setUp(() {
          keeper = AuthSessionKeeper()
            ..createSessionState(adapter)
            ..completeRestore(null);
          states = [];
          events = [];
          keeper.sessionState.listen((_, current) => states.add(current));
          keeper.events.listen(events.add);
        });

        test(
          'When a session begins, '
          'Then the epoch rises, Authenticated is published with the '
          'identity and no token, and a signed-in event is reported',
          () async {
            // Given
            final session = AuthTestSessions.ada(now: clock.now());
            // When
            keeper.begin(session);
            await pumpEventQueue();
            // Then
            expect(keeper.epoch, 1);
            expect(states, [Authenticated(session.identity)]);
            expect(keeper.sessionState.value, Authenticated(session.identity));
            final printed = keeper.sessionState.value.toString();
            expect(printed, isNot(contains(session.tokens.accessToken)));
            expect(printed, isNot(contains(session.tokens.refreshToken)));
            expect(events.last, const AuthSignedInEvent());
          },
        );

        test('When a session is detached and its end published, '
            'Then the epoch rises at detach, the store keeps Authenticated '
            'until the end is published, and Unauthenticated is published '
            'once, then the ended event', () async {
          // Given
          final session = AuthTestSessions.ada(now: clock.now());
          keeper.begin(session);
          // When
          final ended = keeper.detach();
          final epochAfterDetach = keeper.epoch;
          final stateAfterDetach = keeper.sessionState.value;
          keeper.publishEnded(AuthSessionEndReason.signedOut);
          await pumpEventQueue();
          // Then
          expect(ended, session);
          expect(epochAfterDetach, 2);
          expect(stateAfterDetach, Authenticated(session.identity));
          expect(keeper.current, isNull);
          expect(states, [
            Authenticated(session.identity),
            const Unauthenticated(),
          ]);
          expect(
            events.last,
            const AuthSessionEndedEvent(AuthSessionEndReason.signedOut),
          );
        });

        test('When detach is called while signed out, '
            'Then it returns null and the epoch stays', () {
          // Given
          // When
          final ended = keeper.detach();
          // Then
          expect(ended, isNull);
          expect(keeper.epoch, 0);
        });

        test(
          'When a renewal keeps the same identity, '
          'Then nothing is published and a renewed event is reported',
          () async {
            // Given
            final session = AuthTestSessions.ada(now: clock.now());
            keeper.begin(session);
            await pumpEventQueue();
            states.clear();
            // When
            keeper.update(
              AuthTestSessions.ada(
                now: clock.now().add(const Duration(minutes: 1)),
              ),
              refreshTokenRotated: true,
            );
            await pumpEventQueue();
            // Then
            expect(states, isEmpty);
            expect(
              events.last,
              const AuthTokensRenewedEvent(refreshTokenRotated: true),
            );
          },
        );

        test('When a renewal brings changed identity details, '
            'Then the new Authenticated state is published once', () async {
          // Given
          final session = AuthTestSessions.ada(now: clock.now());
          keeper.begin(session);
          await pumpEventQueue();
          states.clear();
          const renamed = UserIdentity(
            userId: 'u-1f6c0a2e',
            displayName: 'Ada Lovelace',
          );
          // When
          keeper.update(
            session.copyWith(identity: renamed),
            refreshTokenRotated: false,
          );
          keeper.update(
            session.copyWith(identity: renamed),
            refreshTokenRotated: false,
          );
          await pumpEventQueue();
          // Then
          expect(states, [const Authenticated(renamed)]);
        });

        test('When the state published equals the one held, '
            'Then it is not published again', () async {
          // Given
          // When
          keeper.publishEnded(AuthSessionEndReason.expired);
          await pumpEventQueue();
          // Then
          expect(states, isEmpty);
        });

        test('When many changes happen, '
            'Then the session state store and the events stay open', () async {
          // Given
          var eventsDone = false;
          keeper.events.listen(null, onDone: () => eventsDone = true);
          // When
          for (var i = 0; i < 3; i++) {
            keeper.begin(AuthTestSessions.ada(now: clock.now()));
            keeper.detach();
            keeper.publishEnded(AuthSessionEndReason.signedOut);
          }
          keeper.resetRestore();
          await pumpEventQueue();
          // Then
          expect(keeper.sessionState.isClosed, isFalse);
          expect(eventsDone, isFalse);
          expect(keeper.epoch, 6);
        });
      });
    });
  }
}
