/// @docImport 'exceptions/auth_demo_data_source_in_production_exception.dart';
library;

import 'package:flutter/widgets.dart';
import 'package:foundations/foundations.dart';

import 'data/data_sources/auth_demo_remote_data_source.dart';
import 'data/data_sources/auth_remote_data_source.dart';
import 'data/local/auth_session_local_store.dart';
import 'data/repositories/auth_session_repository_impl.dart';
import 'domain/auth_session_keeper.dart';
import 'domain/entities/auth_session_end_reason.dart';
import 'domain/entities/auth_credentials.dart';
import 'domain/use_cases/check_expiry.dart';
import 'domain/use_cases/end_session.dart';
import 'domain/use_cases/renew_tokens.dart';
import 'domain/use_cases/restore_session.dart';
import 'domain/use_cases/sign_in.dart';
import 'domain/use_cases/sign_out.dart';
import 'exceptions/auth_demo_data_source_in_production_exception.dart';
import 'exceptions/auth_exception.dart';
import 'l10n/auth_localizations.dart';
import 'presentation/analytics/auth_session_telemetry.dart';
import 'presentation/api/auth_api_call_interceptor.dart';
import 'presentation/inter_module/auth_sign_out_endpoint_provider.dart';
import 'presentation/session/auth_session_publisher.dart';
import 'presentation/sign_in/auth_sign_in_form_state.dart';
import 'presentation/sign_in/auth_sign_in_screen.dart';

/// Micro app that signs the user in and out, keeps the tokens, and
/// publishes the session to the host.
///
/// Use this in a host's Core configuration: create it once, before Core
/// starts, and pass its [sessionChanges] and [signInPath] to Core.
///
/// This is **not** something other micro apps import: they read the session
/// through their context's `session`, and never see a token.
///
/// Built-in: `core_kit`'s `.withAuth()` creates and wires it. A host that
/// wires it by hand lists it first among the micro apps, so it restores the
/// session before the others start. The auth micro app owns its backend: the
/// host never passes a data source.
///
/// Rules:
/// * [sessionChanges] and [signInPath] are ready from construction, and
///   [sessionChanges] is one stream for the object's whole life. Its first
///   event is the session restored in [initialize], signed out included. It
///   never adds an error and never closes.
/// * [initialize] registers the auth micro app's [AuthRemoteDataSource] in
///   `Injector.I` under [microAppId]. For now that is always an
///   [AuthDemoRemoteDataSource] whose access tokens last 60 seconds and
///   refresh tokens 5 minutes, so a renewal shows within a minute. When a
///   test registered one under [microAppId] before [initialize] runs,
///   registering does nothing and returns the test's, which the auth micro
///   app uses instead of the demo.
/// * [initialize] makes the session state store with the host's state
///   adapter, which Core registers in `Injector.I` from version 0.4.0 on. The
///   host gives the adapter to Core only.
/// * [initialize] reads only the secure store, never the network. In the
///   production environment it refuses the demo data source with an
///   [AuthDemoDataSourceInProductionException].
/// * Any micro app signs the user out by requesting the data endpoint
///   `/auth/v1/sign-out`, with no parameters. It answers once the session has
///   ended on the device; the tokens are revoked afterwards, without waiting.
/// * Each start of Core makes a new `Injector.I`, so a test registers its
///   data source again before every start, restart, and retry.
/// * [dispose] keeps [sessionChanges] open, and [initialize] may run again
///   after it, as Core's startup retry does.
/// * No password, token, or username reaches a log, an analytics event, a
///   crash report, or a session state.
///
/// Usage from a host:
/// ```dart
/// final auth = AuthMicroApp();
///
/// await CoreBootstrap.run(
///   runApp,
///   configuration: CoreConfiguration(
///     // …
///     microApps: [auth, ...otherMicroApps],
///     sessionChanges: auth.sessionChanges,
///     signInPath: auth.signInPath,
///     apiInterceptors: [...apiInterceptors, auth.apiCallInterceptor],
///     stateAdapter: const RiverpodStateAdapter(),
///   ),
/// );
/// ```
final class AuthMicroApp implements MicroApp {
  /// Creates the auth micro app.
  ///
  /// Parameters:
  /// * `now` - Optional source of the current time; defaults to
  ///   [DateTime.now]. Tests pass a controlled one, which the demo data
  ///   source also uses.
  AuthMicroApp({this._now = DateTime.now});

  /// Identifier of the auth micro app: `auth`.
  static const String microAppId = 'auth';

  /// Path of the sign-in route: `/auth/sign-in`.
  static const String signInRoutePath = '/auth/sign-in';

  static const Duration _demoAccessTokenLifetime = Duration(seconds: 60);
  static const Duration _demoRefreshTokenLifetime = Duration(minutes: 5);

  final DateTime Function() _now;
  final AuthSessionKeeper _keeper = AuthSessionKeeper();
  late final AuthSessionPublisher _publisher = AuthSessionPublisher(
    keeper: _keeper,
  );
  AuthSessionTelemetry? _telemetry;
  AuthSignInUseCase? _signInUseCase;
  AuthCheckExpiryUseCase? _checkExpiryUseCase;
  AuthEndSessionUseCase? _endSessionUseCase;
  AuthRenewTokensUseCase? _renewTokensUseCase;
  AuthSignOutUseCase? _signOutUseCase;
  late final AuthSignOutEndpointProvider _signOutEndpoint =
      AuthSignOutEndpointProvider(_signOut);

  /// Interceptor that a host lists last among its API interceptors, so every
  /// call of every other micro app carries the signed-in user's access token.
  ///
  /// Before a call, it waits for the session to be restored, then:
  /// * lets the auth micro app's own calls, and every call while signed out,
  ///   through unchanged;
  /// * ends the session and rejects the call as `unauthorized` when the
  ///   refresh token has expired;
  /// * sets `Authorization: Bearer <access token>`, after renewing the
  ///   token when it expires within 30 seconds. One renewal runs at a time,
  ///   and every call waiting for it gets its result;
  /// * rejects the call as `unauthorized` when the backend refuses the
  ///   renewal, which ends the session, or with the renewal's own
  ///   [ApiException] when the backend can't be reached, which keeps it.
  ///
  /// When a call it gave a token comes back `unauthorized`, it renews the
  /// token, unless another call already did, and asks for one retry with
  /// the new token. A refused renewal ends the session, and the caller gets
  /// the `401`.
  ///
  /// The same object for the auth micro app's whole life. Before
  /// [initialize] and after [dispose], it waits for the next restore. The
  /// token is written only into a call's headers: it is never returned,
  /// logged, or published.
  late final ApiCallInterceptor apiCallInterceptor = AuthApiCallInterceptor(
    ownerId: microAppId,
    keeper: _keeper,
    now: _now,
    renew: _renewTokens,
    endSession: _endSession,
  );

  /// Stream of the session states, the same object for the auth micro app's
  /// whole life.
  ///
  /// Each listener first gets the session restored by [initialize], then one
  /// state per change. It never adds an error and never closes.
  Stream<SessionState> get sessionChanges => _publisher.stream;

  /// Path of the sign-in route, which Core's guard opens while signed out.
  String get signInPath => signInRoutePath;

  @override
  String get id => microAppId;

  @override
  Set<String> get storedKeys => const {AuthSessionLocalStore.key};

  /// Registers the data source, restores the session from the secure store,
  /// and completes the first state of [sessionChanges].
  ///
  /// It reads its context from `Injector.I`, under [microAppId], and uses
  /// only its capabilities. It reads the host's [StateAdapter] there too,
  /// unnamed, and makes the session state store with it the first time it
  /// runs. It registers the demo data source there with
  /// `registerSingleton`, and gives the repository the instance that call
  /// returns: the demo, or the one already registered, which registering
  /// leaves in place.
  ///
  /// Throws an [AuthDemoDataSourceInProductionException] before it touches
  /// any store when the environment is production and the registered data
  /// source is an [AuthDemoRemoteDataSource]. A stored session that can't be
  /// used is discarded, and the user starts signed out.
  @override
  Future<void> initialize() async {
    final context = Injector.I.get<MicroAppContext>(instanceName: microAppId)!;
    final stateAdapter = Injector.I.get<StateAdapter>()!;
    final authRemoteDataSource = Injector.I
        .registerSingleton<AuthRemoteDataSource>(
          AuthDemoRemoteDataSource(
            accessTokenLifetime: _demoAccessTokenLifetime,
            refreshTokenLifetime: _demoRefreshTokenLifetime,
            now: _now,
          ),
          instanceName: microAppId,
        );
    if (context.appInfo.environment == AppInfoEnvironment.production &&
        authRemoteDataSource is AuthDemoRemoteDataSource) {
      throw const AuthDemoDataSourceInProductionException();
    }
    _keeper.createSessionState(stateAdapter);
    await _telemetry?.stop();
    final repository = AuthSessionRepositoryImpl(
      dataSource: authRemoteDataSource,
      localStore: AuthSessionLocalStore(store: context.secureKeyValueStore),
      logger: context.logger,
      crashReporter: context.crashReporter,
      now: _now,
    );
    _telemetry = AuthSessionTelemetry(
      keeper: _keeper,
      logger: context.logger,
      analytics: context.analytics,
    )..start();
    _signInUseCase = AuthSignInUseCase(keeper: _keeper, repository: repository);
    final endSession = AuthEndSessionUseCase(
      keeper: _keeper,
      repository: repository,
    );
    _endSessionUseCase = endSession;
    _renewTokensUseCase = AuthRenewTokensUseCase(
      keeper: _keeper,
      repository: repository,
      endSession: endSession,
    );
    _signOutUseCase = AuthSignOutUseCase(
      repository: repository,
      endSession: endSession,
    );
    _checkExpiryUseCase = AuthCheckExpiryUseCase(
      keeper: _keeper,
      endSession: endSession,
      now: _now,
    );
    await AuthRestoreSessionUseCase(keeper: _keeper, repository: repository)();
  }

  /// Waits for the restore, then signs in through the use case that
  /// [initialize] built; answers with a backend error when the auth micro
  /// app was disposed meanwhile.
  Future<Result<void, AuthException>> _signIn(
    AuthCredentials credentials,
  ) async {
    await _keeper.restored;
    final signIn = _signInUseCase;
    if (signIn == null) {
      return const Err(AuthException(type: AuthExceptionType.backendError));
    }
    return signIn(credentials);
  }

  /// Renews the tokens through the use case that [initialize] built; a
  /// renewal after [dispose] is discarded.
  Future<AuthRenewalOutcome> _renewTokens() async {
    final renewTokens = _renewTokensUseCase;
    if (renewTokens == null) return const AuthRenewalDiscarded();
    return renewTokens();
  }

  /// Ends the session through the use case that [initialize] built; does
  /// nothing after [dispose].
  Future<void> _endSession(AuthSessionEndReason reason) async {
    final endSession = _endSessionUseCase;
    if (endSession == null) return;
    await endSession(reason);
  }

  /// Waits for the restore, then signs out through the use case that
  /// [initialize] built; does nothing when the auth micro app was disposed
  /// meanwhile.
  Future<void> _signOut() async {
    await _keeper.restored;
    final signOut = _signOutUseCase;
    if (signOut == null) return;
    await signOut();
  }

  /// Checks whether the session's refresh token has expired, and ends the
  /// session when it has.
  ///
  /// Use this on every return to the foreground: `core_kit`'s lifecycle
  /// watcher calls it from `AppLifecycleListener.onResume`.
  ///
  /// This is **not** a renewal: it never renews and never navigates. Core's
  /// guard moves the user to sign-in once the session ends.
  ///
  /// It waits for the current restore, so called before [initialize] or
  /// after [dispose], it runs after the next [initialize]. An expired
  /// session is deleted from the secure store, then [sessionChanges] adds
  /// `Unauthenticated()`. Signed out, or with a valid refresh token, nothing
  /// changes and nothing is added: time in the background ends nothing by
  /// itself.
  ///
  /// Usage from a host:
  /// ```dart
  /// AppLifecycleListener(onResume: () => unawaited(auth.checkSessionExpiry()));
  /// ```
  ///
  /// Returns when the check is done. Never throws.
  Future<void> checkSessionExpiry() async {
    await _keeper.restored;
    final checkExpiry = _checkExpiryUseCase;
    if (checkExpiry == null) return;
    await checkExpiry();
  }

  @override
  List<MicroAppRouteNode> get routes => [
    MicroAppRoute(
      path: signInRoutePath,
      requiresAuthentication: false,
      builder: (context, parameters, body) => StateScope.group(
        owns: [authSignInFormState],
        child: AuthSignInScreen(signIn: _signIn),
      ),
    ),
  ];

  @override
  List<LocalizationsDelegate<Object?>> get localizationsDelegates => const [
    AuthLocalizations.delegate,
  ];

  @override
  List<DataEndpointProvider> get dataEndpoints => [_signOutEndpoint];

  @override
  List<WidgetEndpointProvider> get widgetEndpoints => const [];

  /// Stops the work [initialize] started, and resets the restore, so the
  /// next listener of [sessionChanges] waits for the next [initialize].
  ///
  /// It keeps the session in memory and never closes [sessionChanges].
  @override
  Future<void> dispose() async {
    final telemetry = _telemetry;
    _telemetry = null;
    _signInUseCase = null;
    _checkExpiryUseCase = null;
    _endSessionUseCase = null;
    _renewTokensUseCase = null;
    _signOutUseCase = null;
    await telemetry?.stop();
    _keeper.resetRestore();
  }
}
