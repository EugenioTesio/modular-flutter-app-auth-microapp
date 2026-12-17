/// @docImport '../auth_micro_app.dart';
/// @docImport '../data/data_sources/auth_demo_remote_data_source.dart';
library;

/// Exception thrown when the auth micro app starts in production with the
/// demo data source.
///
/// Use this to recognize, in a host's startup handler, that a production
/// build started the auth micro app while its only data source is
/// [AuthDemoRemoteDataSource].
///
/// This is **not** an outcome of signing in: it's a wiring mistake, so
/// [AuthMicroApp.initialize] throws it instead of returning it, and the
/// host's startup stops before the first screen.
///
/// Built-in: [AuthMicroApp.initialize] throws it before it touches any
/// store, when the app information's environment is production and the data
/// source registered under the auth micro app's id is an
/// [AuthDemoRemoteDataSource]. Until the auth micro app has a real backend,
/// that is every production start. Core then shows its "startup failed"
/// screen, with this message in non-release builds.
///
/// Usage from a host:
/// ```dart
/// await CoreBootstrap.run(
///   runApp,
///   configuration: configuration,
///   onStartupException: (error, stackTrace) {
///     if (error is AuthDemoDataSourceInProductionException) {
///       // The auth micro app has no real backend yet.
///     }
///   },
/// );
/// ```
final class AuthDemoDataSourceInProductionException implements Exception {
  /// Creates the exception.
  const AuthDemoDataSourceInProductionException();

  /// Returns a message that names the demo data source and the production
  /// environment.
  @override
  String toString() =>
      'AuthDemoDataSourceInProductionException: the auth micro app has only '
      "its demo data source, AuthDemoRemoteDataSource, which can't be used "
      'in the production environment.';
}
