import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp_example/example_configuration.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory [SecureKeyValueStore] for the example's tests.
///
/// Core exports no in-memory store, so tests register it through
/// `CoreConfiguration.overrides`.
final class ExampleTestStore implements SecureKeyValueStore {
  /// Values the store holds, by key.
  final Map<String, String> values = {};

  @override
  Future<Result<String?, StorageException>> read(String key) async =>
      Ok(values[key]);

  @override
  Future<Result<void, StorageException>> write(String key, String value) async {
    values[key] = value;
    return const Ok(null);
  }

  @override
  Future<Result<void, StorageException>> delete(String key) async {
    values.remove(key);
    return const Ok(null);
  }

  @override
  Future<Result<bool, StorageException>> containsKey(String key) async =>
      Ok(values.containsKey(key));
}

/// The example started on the real Core, with in-memory stores.
///
/// Core reads app information and the install marker through plugins.
/// `flutter test` registers neither, and Core catches that and goes on, but
/// the replies arrive on the real event loop, which a widget test doesn't
/// run while it waits. So the host starts Core without awaiting it, and
/// alternates a turn of the real event loop with a pump until Core hands
/// over its app.
final class ExampleTestHost {
  ExampleTestHost._(this.auth);

  /// The auth micro app the example runs.
  final AuthMicroApp auth;

  /// The general store, which Core also reads.
  final ExampleTestStore generalStore = ExampleTestStore();

  /// The secure store every micro app gets.
  final ExampleTestStore secureStore = ExampleTestStore();

  /// Errors that stopped a startup, in order.
  final List<Object> startupExceptions = [];

  /// Starts the example's configuration and settles.
  ///
  /// Parameters:
  /// * [tester] - The widget tester to pump the app with.
  /// * [environment] - Environment the example starts in; defaults to
  ///   development.
  /// * [auth] - Optional auth micro app; defaults to the example's own.
  /// * [sessionChanges] - Optional session stream that replaces the auth
  ///   micro app's, so a test publishes the states itself.
  static Future<ExampleTestHost> start(
    WidgetTester tester, {
    AppInfoEnvironment environment = AppInfoEnvironment.development,
    AuthMicroApp? auth,
    Stream<SessionState>? sessionChanges,
  }) async {
    final host = ExampleTestHost._(auth ?? ExampleConfiguration.createAuth());
    final configuration =
        ExampleConfiguration.build(
          environment: environment,
          auth: host.auth,
        ).copyWith(
          sessionChanges: sessionChanges,
          overrides: (injector) => injector
            ..registerSingleton<KeyValueStore>(host.generalStore)
            ..registerSingleton<SecureKeyValueStore>(host.secureStore),
        );
    Widget? app;
    CoreRuntime? runtime;
    unawaited(
      CoreBootstrap.run(
        (built) => app = built,
        configuration: configuration,
        onStartupException: (error, stackTrace) =>
            host.startupExceptions.add(error),
      ).then((value) => runtime = value),
    );
    for (var turn = 0; turn < 500 && runtime == null; turn++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    final started = runtime;
    if (started == null) fail('Core did not finish within 500 turns');
    addTearDown(started.dispose);
    await tester.pumpWidget(app!);
    await tester.pumpAndSettle();
    return host;
  }
}
