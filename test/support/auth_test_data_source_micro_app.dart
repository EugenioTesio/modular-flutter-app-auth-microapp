import 'package:auth_microapp/auth_microapp.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

/// Test-only micro app that registers a data source under the auth micro
/// app's id before the auth micro app initializes.
///
/// The auth micro app's own `registerSingleton` then does nothing and
/// returns [dataSource], which the auth micro app uses instead of its demo. List
/// this micro app before the auth micro app. Each start of Core makes a new
/// injector and runs [initialize] again, so the data source is registered
/// again after a restart or a retry.
final class AuthTestDataSourceMicroApp implements MicroApp {
  /// Creates the micro app.
  ///
  /// Parameters:
  /// * [dataSource] - The data source to register under `auth`.
  AuthTestDataSourceMicroApp(this.dataSource);

  /// Identifier of this micro app: `auth_test_data_source`.
  static const String microAppId = 'auth_test_data_source';

  /// Data source it registers under the auth micro app's id.
  final AuthRemoteDataSource dataSource;

  @override
  String get id => microAppId;

  @override
  Set<String> get storedKeys => const {};

  @override
  Future<void> initialize() async =>
      Injector.I.registerSingleton<AuthRemoteDataSource>(
        dataSource,
        instanceName: AuthMicroApp.microAppId,
      );

  @override
  List<MicroAppRouteNode> get routes => const [];

  @override
  List<LocalizationsDelegate<Object?>> get localizationsDelegates => const [];

  @override
  List<DataEndpointProvider> get dataEndpoints => const [];

  @override
  List<WidgetEndpointProvider> get widgetEndpoints => const [];

  @override
  Future<void> dispose() async {}
}
