import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'example_configuration.dart';

/// Starts the example on the full Core, in the environment that
/// `--dart-define=AUTH_EXAMPLE_ENVIRONMENT` names, development by default.
Future<void> main() async {
  final environment = AppInfoEnvironment.values.byName(
    const String.fromEnvironment(
      'AUTH_EXAMPLE_ENVIRONMENT',
      defaultValue: 'development',
    ),
  );
  await CoreBootstrap.run(
    runApp,
    configuration: ExampleConfiguration.build(
      environment: environment,
      auth: ExampleConfiguration.createAuth(),
    ),
  );
}
