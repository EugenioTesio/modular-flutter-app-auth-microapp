// Feature: The example wires the auth micro app like core_kit
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp_example/example_auth_lifecycle_watcher.dart';
import 'package:auth_microapp_example/example_configuration.dart';
import 'package:auth_microapp_example/sample/sample_micro_app.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group("Given the example's configuration", () {
    late AuthMicroApp auth;
    late CoreConfiguration configuration;
    setUp(() {
      auth = ExampleConfiguration.createAuth();
      configuration = ExampleConfiguration.build(
        environment: AppInfoEnvironment.development,
        auth: auth,
      );
    });

    test('When its micro apps are read, '
        'Then the auth micro app is first and the sample second', () {
      // Given
      // When
      final ids = [for (final app in configuration.microApps) app.id];
      // Then
      expect(ids, [AuthMicroApp.microAppId, SampleMicroApp.microAppId]);
      expect(identical(configuration.microApps.first, auth), isTrue);
    });

    test('When its session wiring is read, '
        "Then it is the auth micro app's stream and sign-in path", () {
      // Given
      // When
      final sessionChanges = configuration.sessionChanges;
      // Then
      expect(identical(sessionChanges, auth.sessionChanges), isTrue);
      expect(configuration.signInPath, '/auth/sign-in');
    });

    testWidgets('When its app wrappers are read, '
        "Then the only one is the lifecycle watcher, over the auth micro "
        "app's expiry check", (tester) async {
      // Given
      Widget? wrapped;
      const child = SizedBox.shrink();
      // When
      await tester.pumpWidget(
        Builder(
          builder: (context) =>
              wrapped = configuration.appWrappers.single(context, child),
        ),
      );
      // Then
      expect(configuration.appWrappers, hasLength(1));
      expect(
        wrapped,
        isA<ExampleAuthLifecycleWatcher>()
            .having((watcher) => watcher.child, 'child', same(child))
            .having(
              (watcher) => watcher.onResume,
              'onResume',
              auth.checkSessionExpiry,
            ),
      );
    });

    test('When its API interceptors are read, '
        "Then the only one is the auth micro app's own", () {
      // Given
      // When
      final interceptors = configuration.apiInterceptors;
      // Then
      expect(interceptors.single, same(auth.apiCallInterceptor));
    });

    test('When its telemetry is read, '
        "Then it is Core's own, because the example passes none", () {
      // Given
      // When
      // Then
      expect(configuration.hostType, CoreHostType.example);
      expect(configuration.analytics, isA<CoreAnalytics>());
      expect(configuration.crashReporter, isA<CoreCrashReporter>());
      expect(configuration.logger, isA<CoreAppLogger>());
      expect(configuration.featureFlags, isA<CoreFeatureFlags>());
    });

    test('When its addresses and start are read, '
        'Then every environment uses the .invalid address, and the sample '
        'is the initial location', () {
      // Given
      // When
      final values = configuration.environmentValues;
      // Then
      expect(values.keys.toSet(), AppInfoEnvironment.values.toSet());
      for (final value in values.values) {
        expect(value.baseUrl, Uri.parse('https://api.auth-example.invalid'));
      }
      expect(configuration.initialLocation, SampleMicroApp.homePath);
      expect(
        identical(
          configuration.stateAdapter,
          ExampleConfiguration.stateAdapter,
        ),
        isTrue,
      );
    });
  });
}
