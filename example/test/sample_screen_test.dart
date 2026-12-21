// Feature: The sample screen shows the signed-in user
import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/example_test_host.dart';

void main() {
  late StreamController<SessionState> sessions;
  setUp(() => sessions = StreamController<SessionState>());
  tearDown(() => sessions.close());

  group('Given a signed-in user with a display name and an email', () {
    testWidgets('When the sample screen shows, '
        'Then it shows the display name and the email', (tester) async {
      // Given
      sessions.add(
        const Authenticated(
          UserIdentity(
            userId: 'u-1',
            displayName: 'Ada Demo',
            email: 'ada@example.com',
          ),
        ),
      );
      // When
      await ExampleTestHost.start(tester, sessionChanges: sessions.stream);
      // Then
      expect(find.text('Signed in'), findsOneWidget);
      expect(find.text('Ada Demo'), findsOneWidget);
      expect(find.text('ada@example.com'), findsOneWidget);
      expect(find.text('Signed-in user'), findsNothing);
      expect(find.text('u-1'), findsNothing);
    });
  });

  group('Given a signed-in user with neither a display name nor an email', () {
    testWidgets('When the sample screen shows, '
        'Then it shows the generic label', (tester) async {
      // Given
      sessions.add(const Authenticated(UserIdentity(userId: 'u-2')));
      // When
      await ExampleTestHost.start(tester, sessionChanges: sessions.stream);
      // Then
      expect(find.text('Signed-in user'), findsOneWidget);
      expect(find.text('u-2'), findsNothing);
    });
  });

  group('Given the sample screen shows a signed-in user', () {
    testWidgets('When the identity details change, '
        'Then the screen follows them', (tester) async {
      // Given
      sessions.add(
        const Authenticated(UserIdentity(userId: 'u-3', displayName: 'Ada')),
      );
      await ExampleTestHost.start(tester, sessionChanges: sessions.stream);
      // When
      sessions.add(
        const Authenticated(
          UserIdentity(userId: 'u-3', displayName: 'Ada Lovelace'),
        ),
      );
      await tester.pumpAndSettle();
      // Then
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('Ada'), findsNothing);
    });
  });
}
