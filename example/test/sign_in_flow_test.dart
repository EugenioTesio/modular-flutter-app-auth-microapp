// Feature: Sign in through the example
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/example_test_host.dart';

void main() {
  group('Given the example on the sign-in screen', () {
    testWidgets('When the user signs in as ada with the demo password, '
        "Then Core's guard opens the sample screen with Ada's name and "
        'email', (tester) async {
      // Given
      await ExampleTestHost.start(tester);
      // When
      await tester.enterText(find.byType(EditableText).at(0), 'ada');
      await tester.enterText(find.byType(EditableText).at(1), 'demo-pass-1');
      await tester.tap(find.widgetWithText(DsButton, 'Sign in'));
      await tester.pumpAndSettle();
      // Then
      expect(find.text('Signed in'), findsOneWidget);
      expect(find.text('Ada Demo'), findsOneWidget);
      expect(find.text('ada@example.com'), findsOneWidget);
    });
  });
}
