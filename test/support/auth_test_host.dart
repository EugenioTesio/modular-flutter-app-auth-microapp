import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_probe_micro_app.dart';
import 'auth_test_data_source_micro_app.dart';
import 'auth_test_state_adapters.dart';
import 'auth_test_store.dart';

/// Host that the auth micro app's tests start: the real Core, with the auth
/// micro app first and the probe second.
///
/// Stores are in memory, registered through `CoreConfiguration.overrides`:
/// [generalStore] as the general store, and [store] as the auth micro app's
/// secure store. Core's own telemetry records every output into [logs],
/// [analyticsEvents], and [crashReports].
///
/// The auth micro app registers its own data source in `Injector.I` under
/// `auth` when it initializes, unless one is registered already. A test
/// that passes [dataSource] gets an [AuthTestDataSourceMicroApp] listed
/// before the auth micro app, which registers it first on every start,
/// restart, and retry.
///
/// The host gives its [stateAdapter] to Core only. Core registers it in
/// `Injector.I`, where the auth micro app reads it.
///
/// Core reads app information and the install marker through plugins.
/// `flutter test` registers neither, and Core catches that and goes on, but
/// the replies arrive on the real event loop, which a widget test doesn't
/// run while it waits. So the host starts Core without awaiting it, and
/// alternates a turn of the real event loop with a pump until Core hands
/// over its app. Everything else stays in the test's fake time. [retry]
/// drives Core's startup retry the same way.
final class AuthTestHost {
  AuthTestHost._({
    required this.auth,
    required this.probe,
    required this.store,
    required this.environment,
    required this.dataSource,
    required this.stateAdapter,
  });

  /// Address every environment uses. The `.invalid` domain never resolves.
  static final Uri baseUrl = Uri.parse('https://api.auth-test.invalid');

  /// The auth micro app.
  final AuthMicroApp auth;

  /// The probe micro app.
  final AuthProbeMicroApp probe;

  /// The auth micro app's secure store.
  final AuthTestStore store;

  /// The general store, which Core also reads.
  final AuthTestStore generalStore = AuthTestStore();

  /// Environment Core starts in.
  final AppInfoEnvironment environment;

  /// Optional data source registered before the auth micro app initializes;
  /// `null` keeps the auth micro app's demo.
  final AuthRemoteDataSource? dataSource;

  /// State adapter the host gives Core.
  final StateAdapter stateAdapter;

  /// Core's logger, given to Core as the host's.
  final CoreAppLogger logger = CoreAppLogger();

  /// Core's analytics, given to Core as the host's.
  final CoreAnalytics analytics = CoreAnalytics();

  /// Core's crash reporter, given to Core as the host's.
  final CoreCrashReporter crashReporter = CoreCrashReporter();

  /// Log entries, in order.
  final List<CoreLogEntry> logs = [];

  /// Analytics events, in order.
  final List<CoreAnalyticsEvent> analyticsEvents = [];

  /// Crash reports, in order.
  final List<CoreCrashReport> crashReports = [];

  /// Errors that stopped a startup, in order.
  final List<Object> startupExceptions = [];

  /// Number of times Core was started.
  int startCount = 0;

  /// Time the last start took on the test's clock, until Core handed over
  /// its app. Core waits up to 5 s for the session's first state, so a start
  /// under 1 s had it without that wait.
  Duration startupDuration = Duration.zero;

  CoreRuntime? _runtime;
  Widget? _pendingApp;

  /// Runtime of the last start.
  CoreRuntime get runtime => _runtime!;

  /// Starts the host, and settles on the probe's route, which Core's guard
  /// turns into the sign-in screen while signed out.
  ///
  /// Parameters:
  /// * [tester] - The widget tester to pump the app with.
  /// * [auth] - Optional auth micro app; defaults to a new one.
  /// * [dataSource] - Optional data source the auth micro app uses instead
  ///   of its demo; defaults to the demo.
  /// * [environment] - Environment Core starts in; defaults to development.
  /// * [store] - Optional secure store of the auth micro app; defaults to an
  ///   empty one.
  /// * [probe] - Optional probe; defaults to one that initializes normally.
  /// * [stateAdapter] - State adapter the host gives Core; defaults to
  ///   Riverpod.
  static Future<AuthTestHost> start(
    WidgetTester tester, {
    AuthMicroApp? auth,
    AuthRemoteDataSource? dataSource,
    AppInfoEnvironment environment = AppInfoEnvironment.development,
    AuthTestStore? store,
    AuthProbeMicroApp? probe,
    StateAdapter stateAdapter = AuthTestStateAdapters.riverpod,
  }) async {
    final host = AuthTestHost._(
      auth: auth ?? AuthMicroApp(),
      probe: probe ?? AuthProbeMicroApp(),
      store: store ?? AuthTestStore(),
      environment: environment,
      dataSource: dataSource,
      stateAdapter: stateAdapter,
    );
    final subscriptions = [
      host.logger.entries.listen(host.logs.add),
      host.analytics.events.listen(host.analyticsEvents.add),
      host.crashReporter.reports.listen(host.crashReports.add),
    ];
    addTearDown(() async {
      await host._runtime?.dispose();
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    });
    await host._run(tester);
    return host;
  }

  /// Disposes the runtime, and with it the micro apps, then starts Core
  /// again with the same micro apps and stores, as an app restart does.
  ///
  /// Parameters:
  /// * [tester] - The widget tester to pump the app with.
  Future<void> restart(WidgetTester tester) async {
    var disposed = false;
    unawaited(runtime.dispose().then((_) => disposed = true));
    await _driveUntil(tester, () => disposed);
    await tester.pumpWidget(const SizedBox.shrink());
    await _run(tester);
  }

  /// Taps "Try again" on the startup failed screen, drives Core's retry
  /// until it hands over its app, and settles.
  ///
  /// Parameters:
  /// * [tester] - The widget tester to tap and pump with.
  Future<void> retry(WidgetTester tester) async {
    await tester.tap(find.text('Try again'));
    await _driveUntil(tester, () => _pendingApp != null);
    await _pumpPendingApp(tester);
  }

  Future<void> _run(WidgetTester tester) async {
    startCount++;
    final startedAt = tester.binding.clock.now();
    CoreRuntime? runtime;
    unawaited(
      CoreBootstrap.run(
        (app) => _pendingApp = app,
        configuration: _configuration(),
        onStartupException: (error, stackTrace) => startupExceptions.add(error),
      ).then((value) => runtime = value),
    );
    await _driveUntil(tester, () => runtime != null);
    startupDuration = tester.binding.clock.now().difference(startedAt);
    _runtime = runtime;
    await _pumpPendingApp(tester);
  }

  /// Alternates a turn of the real event loop, where plugin replies arrive,
  /// with a pump, which runs what they complete, until [isDone]. Core's
  /// startup and its disposal both need it.
  static Future<void> _driveUntil(
    WidgetTester tester,
    bool Function() isDone,
  ) async {
    for (var turn = 0; turn < 500 && !isDone(); turn++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    if (!isDone()) fail('Core did not finish within 500 turns');
  }

  Future<void> _pumpPendingApp(WidgetTester tester) async {
    final app = _pendingApp;
    _pendingApp = null;
    if (app != null) await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  CoreConfiguration _configuration() => CoreConfiguration(
    hostType: CoreHostType.example,
    microApps: [
      if (dataSource case final dataSource?)
        AuthTestDataSourceMicroApp(dataSource),
      auth,
      probe,
    ],
    environment: environment,
    environmentValues: {
      for (final value in AppInfoEnvironment.values)
        value: CoreEnvironmentValues(baseUrl: baseUrl),
    },
    sessionChanges: auth.sessionChanges,
    signInPath: auth.signInPath,
    apiInterceptors: [auth.apiCallInterceptor],
    analytics: analytics,
    crashReporter: crashReporter,
    logger: logger,
    overrides: (injector) => injector
      ..registerSingleton<KeyValueStore>(generalStore)
      ..registerSingleton<SecureKeyValueStore>(
        store,
        instanceName: AuthMicroApp.microAppId,
      ),
    stateAdapter: stateAdapter,
    initialLocation: AuthProbeMicroApp.homePath,
    notFoundBuilder: (context, location) =>
        AuthTestScreen(title: 'Not found: $location'),
    startupExceptionBuilder: (context, details, retry) =>
        AuthTestScreen(title: 'Startup failed', onRetry: retry),
  );
}

/// Plain screen for "not found" and "startup failed", with an optional
/// "Try again" button.
final class AuthTestScreen extends StatelessWidget {
  /// Creates the screen.
  ///
  /// Parameters:
  /// * [title] - Text the screen shows.
  /// * [onRetry] - Optional callback of the "Try again" button; no button
  ///   when `null`.
  const AuthTestScreen({required this.title, this.onRetry, super.key});

  /// Text the screen shows.
  final String title;

  /// Optional callback of the "Try again" button.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final onRetry = this.onRetry;
    return DsPageScaffold(
      title: title,
      body: const SizedBox.shrink(),
      primaryAction: onRetry == null
          ? null
          : DsButton(label: 'Try again', onPressed: onRetry),
    );
  }
}
