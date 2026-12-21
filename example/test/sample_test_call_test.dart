// Feature: Send a test call from the sample screen
import 'package:auth_microapp_example/sample/sample_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/example_test_host.dart';

void main() {
  group('Given ada signed in on the sample screen', () {
    testWidgets('When the user sends a test call, '
        'Then the call goes out, and the screen shows its outcome', (
      tester,
    ) async {
      // Given
      await ExampleTestHost.start(tester);
      await tester.enterText(find.byType(EditableText).at(0), 'ada');
      await tester.enterText(find.byType(EditableText).at(1), 'demo-pass-1');
      await tester.tap(find.widgetWithText(DsButton, 'Sign in'));
      await tester.pumpAndSettle();
      // When
      await tester.tap(find.text(SampleTestCallView.actionLabel));
      for (var turn = 0; turn < 200; turn++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      // Then
      // The test binding answers every HTTP request with 400, so the call
      // reaches the network and comes back as a client error.
      expect(find.text('clientError'), findsOneWidget);
      expect(
        tester
            .widget<DsButton>(
              find.widgetWithText(DsButton, SampleTestCallView.actionLabel),
            )
            .onPressed,
        isNotNull,
      );
    });
  });
}
