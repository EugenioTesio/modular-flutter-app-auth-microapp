import 'package:flutter/widgets.dart';
import 'package:foundations/foundations.dart';

/// Test-only micro app that stands for any other micro app of the host.
///
/// It has one route, `/probe`, that requires sign-in, and no stored keys.
/// Its `initialize` keeps its [MicroAppContext], so tests read the session,
/// request the sign-out endpoint, and send calls through Core.
final class AuthProbeMicroApp implements MicroApp {
  /// Creates the probe.
  ///
  /// Parameters:
  /// * [failFirstInitialize] - Whether the first `initialize` throws, for
  ///   Core's startup retry; defaults to `false`.
  AuthProbeMicroApp({this.failFirstInitialize = false});

  /// Identifier of the probe: `probe`.
  static const String microAppId = 'probe';

  /// Path of the probe's only route, which requires sign-in.
  static const String homePath = '/probe';

  /// Text the probe's screen shows.
  static const String homeTitle = 'Probe home';

  /// Whether the first `initialize` throws.
  final bool failFirstInitialize;

  /// Number of times `initialize` was called.
  int initializeCount = 0;

  MicroAppContext? _context;

  /// Context Core registered under the probe's id, from its last
  /// `initialize`.
  MicroAppContext get context => _context!;

  @override
  String get id => microAppId;

  @override
  Set<String> get storedKeys => const {};

  @override
  Future<void> initialize() async {
    initializeCount++;
    if (failFirstInitialize && initializeCount == 1) {
      throw StateError('probe: first initialize fails on purpose');
    }
    _context = Injector.I.get<MicroAppContext>(instanceName: microAppId)!;
  }

  @override
  List<MicroAppRouteNode> get routes => [
    MicroAppRoute(
      path: homePath,
      builder: (context, parameters, body) => const AuthProbeScreen(),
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

/// Screen of the probe's only route.
final class AuthProbeScreen extends StatelessWidget {
  /// Creates the probe's screen.
  const AuthProbeScreen({super.key});

  @override
  Widget build(BuildContext context) => const DsPageScaffold(
    title: AuthProbeMicroApp.homeTitle,
    body: SizedBox.shrink(),
  );
}
