// Feature: Sign out from the sample screen
import 'package:auth_microapp_example/sample/sample_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/example_test_host.dart';

void main() {
  Future<void> signIn(
    WidgetTester tester, {
    required String username,
    required String password,
  }) async {
    await tester.enterText(find.byType(EditableText).at(0), username);
    await tester.enterText(find.byType(EditableText).at(1), password);
    await tester.tap(find.widgetWithText(DsButton, 'Sign in'));
    await tester.pumpAndSettle();
  }

  group('Given ada signed in on the sample screen', () {
    testWidgets('When she signs out and grace signs in, '
        'Then the sign-in screen shows within 2 s, and the sample screen '
        'then shows Grace', (tester) async {
      // Given
      final host = await ExampleTestHost.start(tester);
      await signIn(tester, username: 'ada', password: 'demo-pass-1');
      expect(find.text('Ada Demo'), findsOneWidget);
      // When
      final startedAt = tester.binding.clock.now();
      await tester.tap(find.text(SampleScreen.signOutLabel));
      await tester.pumpAndSettle();
      // Then
      expect(
        tester.binding.clock.now().difference(startedAt),
        lessThan(const Duration(seconds: 2)),
      );
      expect(find.widgetWithText(DsButton, 'Sign in'), findsOneWidget);
      expect(find.text('Ada Demo'), findsNothing);
      expect(host.secureStore.values, isEmpty);
      // When
      await signIn(tester, username: 'grace', password: 'demo-pass-2');
      // Then
      expect(find.text('Grace Demo'), findsOneWidget);
      expect(find.text('grace@example.com'), findsOneWidget);
      expect(find.text('Ada Demo'), findsNothing);
    });
  });
}
