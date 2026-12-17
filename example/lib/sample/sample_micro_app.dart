import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'sample_screen.dart';

/// Micro app that stands for any other micro app of the example: its only
/// screen needs sign-in, and it never sees a token.
///
/// It reads the session through its context, as every micro app does.
final class SampleMicroApp implements MicroApp {
  /// Identifier of the sample: `sample`.
  static const String microAppId = 'sample';

  /// Path of the sample's only route, which needs sign-in and is the
  /// example's initial location.
  static const String homePath = '/sample';

  MicroAppContext? _context;

  @override
  String get id => microAppId;

  @override
  Set<String> get storedKeys => const {};

  @override
  Future<void> initialize() async =>
      _context = Injector.I.get<MicroAppContext>(instanceName: microAppId)!;

  @override
  List<MicroAppRouteNode> get routes => [
    MicroAppRoute(
      path: homePath,
      builder: (context, parameters, body) => SampleScreen(
        session: _context!.session,
        apiClient: _context!.apiClient,
        communication: _context!.communication,
      ),
    ),
  ];

  @override
  List<LocalizationsDelegate<Object?>> get localizationsDelegates => const [];

  @override
  List<DataEndpointProvider> get dataEndpoints => const [];

  @override
  List<WidgetEndpointProvider> get widgetEndpoints => const [];

  @override
  Future<void> dispose() async => _context = null;
}
