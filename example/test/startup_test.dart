// Feature: Start the example
import 'package:auth_microapp/auth_microapp.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/example_test_host.dart';

void main() {
  group('Given the example in development', () {
    testWidgets('When it starts, '
        'Then the sign-in screen is the first screen', (tester) async {
      // Given
      // When
      final host = await ExampleTestHost.start(tester);
      // Then
      expect(host.startupExceptions, isEmpty);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Signed in'), findsNothing);
    });
  });

  group('Given the example in production', () {
    testWidgets('When it starts, '
        'Then the demo data source stops startup, and the startup failed '
        'screen shows', (tester) async {
      // Given
      // When
      final host = await ExampleTestHost.start(
        tester,
        environment: AppInfoEnvironment.production,
      );
      // Then
      expect(
        host.startupExceptions.single,
        isA<AuthDemoDataSourceInProductionException>(),
      );
      expect(find.text("The app couldn't start"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Username'), findsNothing);
    });
  });
}
