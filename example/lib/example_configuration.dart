import 'package:auth_microapp/auth_microapp.dart';
import 'package:core/core.dart';
import 'package:switchable_state_riverpod/switchable_state_riverpod.dart';

import 'example_auth_lifecycle_watcher.dart';
import 'example_screens.dart';
import 'sample/sample_micro_app.dart';

/// Core configuration of the example, shared by `main` and the tests.
///
/// It wires the auth micro app the way `core_kit`'s `.withAuth()` does:
/// first among the micro apps, with its session stream and sign-in path, and
/// with [ExampleAuthLifecycleWatcher] as its only app wrapper and the auth
/// micro app's [AuthMicroApp.apiCallInterceptor] as its only API
/// interceptor, listed as is: it is Foundations' `ApiCallInterceptor`,
/// which Core runs directly. It passes no analytics, crash reporter, logger,
/// or feature flags, so Core's own print what the auth micro app sends.
abstract final class ExampleConfiguration {
  /// State adapter of the example, given to both the auth micro app and
  /// Core.
  static const StateAdapter stateAdapter = RiverpodStateAdapter();

  /// Address every environment uses. The `.invalid` domain never resolves,
  /// so the example needs no backend.
  static final Uri baseUrl = Uri.parse('https://api.auth-example.invalid');

  /// Returns the auth micro app, over the example's state adapter. It
  /// brings its own demo data source: access tokens that last 60 seconds,
  /// and refresh tokens that last 5 minutes.
  static AuthMicroApp createAuth() => AuthMicroApp(stateAdapter: stateAdapter);

  /// Returns the example's Core configuration.
  ///
  /// Parameters:
  /// * [environment] - The environment the example starts in.
  /// * [auth] - The auth micro app to wire.
  static CoreConfiguration build({
    required AppInfoEnvironment environment,
    required AuthMicroApp auth,
  }) => CoreConfiguration(
    hostType: CoreHostType.example,
    microApps: [auth, SampleMicroApp()],
    environment: environment,
    environmentValues: {
      for (final value in AppInfoEnvironment.values)
        value: CoreEnvironmentValues(baseUrl: baseUrl),
    },
    sessionChanges: auth.sessionChanges,
    signInPath: auth.signInPath,
    stateAdapter: stateAdapter,
    appWrappers: [ExampleAuthLifecycleWatcher.wrapperFor(auth)],
    apiInterceptors: [auth.apiCallInterceptor],
    initialLocation: SampleMicroApp.homePath,
    notFoundBuilder: ExampleScreens.notFound,
    startupExceptionBuilder: ExampleScreens.startupFailed,
  );
}
