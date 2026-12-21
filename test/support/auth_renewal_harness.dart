import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/data/repositories/auth_session_repository_impl.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/domain/use_cases/end_session.dart';
import 'package:auth_microapp/src/domain/use_cases/renew_tokens.dart';
import 'package:auth_microapp/src/domain/use_cases/sign_in.dart';
import 'package:auth_microapp/src/domain/use_cases/sign_out.dart';
import 'package:auth_microapp/src/presentation/analytics/auth_session_telemetry.dart';
import 'package:auth_microapp/src/presentation/api/auth_api_call_interceptor.dart';
import 'package:core/core.dart';

import 'auth_test_sessions.dart';
import 'auth_test_state_adapters.dart';
import 'auth_test_store.dart';
import 'controlled_clock.dart';
import 'data_source_variants.dart';
import 'recording_api_call_handler.dart';
import 'scripted_remote_data_source.dart';

/// The renewal, sign-in, sign-out, and interceptor parts of the auth micro app, wired as its
/// composition root wires them, over a scripted data source, an in-memory
/// store, and a controlled clock.
final class AuthRenewalHarness {
  /// Creates the parts, with the telemetry started and every log, analytics
  /// event, session state, and session event collected.
  ///
  /// Parameters:
  /// * [variant] - The data source that answers.
  AuthRenewalHarness(this.variant) {
    final repository = AuthSessionRepositoryImpl(
      dataSource: source,
      localStore: AuthSessionLocalStore(store: store),
      logger: logger,
      crashReporter: CoreCrashReporter(),
      now: clock.now,
    );
    endSession = AuthEndSessionUseCase(keeper: keeper, repository: repository);
    renewTokens = AuthRenewTokensUseCase(
      keeper: keeper,
      repository: repository,
      endSession: endSession,
    );
    signIn = AuthSignInUseCase(keeper: keeper, repository: repository);
    signOut = AuthSignOutUseCase(
      repository: repository,
      endSession: endSession,
    );
    interceptor = AuthApiCallInterceptor(
      ownerId: 'auth',
      keeper: keeper,
      now: clock.now,
      renew: renewTokens.call,
      endSession: endSession.call,
    );
    logger.entries.listen(logs.add);
    analytics.events.listen(analyticsEvents.add);
    keeper.events.listen(events.add);
    keeper.sessionState.listen((_, state) => states.add(state));
    telemetry = AuthSessionTelemetry(
      keeper: keeper,
      logger: logger,
      analytics: analytics,
    )..start();
  }

  /// Data source variant the parts run over.
  final AuthDataSourceVariant variant;

  /// Clock every part reads.
  final ControlledClock clock = ControlledClock();

  /// Secure store the session is kept in.
  final AuthTestStore store = AuthTestStore();

  /// Backend the parts call, which records the calls.
  late final ScriptedRemoteDataSource source = variant.create(now: clock.now);

  /// Keeper of the session.
  final AuthSessionKeeper keeper = AuthSessionKeeper()
    ..createSessionState(AuthTestStateAdapters.riverpod);

  /// Logger the repository and the telemetry write to.
  final CoreAppLogger logger = CoreAppLogger();

  /// Analytics the telemetry sends to.
  final CoreAnalytics analytics = CoreAnalytics();

  /// Every log entry written.
  final List<CoreLogEntry> logs = [];

  /// Every analytics event sent.
  final List<CoreAnalyticsEvent> analyticsEvents = [];

  /// Every session event recorded.
  final List<AuthSessionEvent> events = [];

  /// Every session state published.
  final List<SessionState> states = [];

  /// End-session use case.
  late final AuthEndSessionUseCase endSession;

  /// Renewal use case.
  late final AuthRenewTokensUseCase renewTokens;

  /// Sign-in use case.
  late final AuthSignInUseCase signIn;

  /// Sign-out use case.
  late final AuthSignOutUseCase signOut;

  /// Interceptor under test.
  late final AuthApiCallInterceptor interceptor;

  /// Telemetry that logs and reports the session events.
  late final AuthSessionTelemetry telemetry;

  /// Returns a new `GET /me` call, as Core builds one before the
  /// interceptors run.
  ///
  /// Parameters:
  /// * [owner] - Id of the calling micro app; defaults to `probe`, and
  ///   `null` is the host.
  static ApiCall newCall({String? owner = 'probe'}) => ApiCall(
    method: ApiMethod.get,
    uri: Uri.parse('https://api.example.test/me'),
    owner: owner,
  );

  /// Runs the interceptor's `onRequest` on [call], and returns its decision
  /// as a result: `Ok` to go on, `Err` to stop.
  ///
  /// Parameters:
  /// * [call] - The call; its headers hold the token afterwards.
  Future<Result<void, ApiException>> request(ApiCall call) async {
    final handler = RecordingApiCallRequestHandler();
    await interceptor.onRequest(call, handler);
    return handler.result;
  }

  /// Runs the interceptor's `onError` on [call] with [exception], and
  /// returns its single decision.
  ///
  /// Parameters:
  /// * [call] - The call as it was sent.
  /// * [exception] - Why it failed; defaults to `unauthorized`.
  Future<RecordedApiCallDecision> fail(
    ApiCall call, {
    ApiException exception = const ApiException(
      type: ApiExceptionType.unauthorized,
    ),
  }) async {
    final handler = RecordingApiCallErrorHandler();
    await interceptor.onError(call, exception, handler);
    return handler.decision;
  }

  /// Restores Ada's session, issued now, and stores it.
  ///
  /// Parameters:
  /// * [accessTokenLifetime] - How long the access token lasts.
  /// * [refreshTokenLifetime] - How long the refresh token lasts.
  AuthSession restoreAda({
    Duration accessTokenLifetime = const Duration(minutes: 15),
    Duration refreshTokenLifetime = const Duration(days: 30),
  }) {
    final session = AuthTestSessions.ada(
      now: clock.now(),
      accessTokenLifetime: accessTokenLifetime,
      refreshTokenLifetime: refreshTokenLifetime,
    );
    store.values[AuthSessionLocalStore.key] = AuthTestSessions.stored(session);
    keeper.completeRestore(session);
    return session;
  }
}
