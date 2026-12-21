// Feature: Session telemetry
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/auth_session_keeper.dart';
import 'package:auth_microapp/src/domain/entities/auth_session_end_reason.dart';
import 'package:auth_microapp/src/domain/events/auth_session_event.dart';
import 'package:auth_microapp/src/presentation/analytics/auth_session_telemetry.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_state_adapters.dart';

void main() {
  late AuthSessionKeeper keeper;
  late CoreAppLogger logger;
  late CoreAnalytics analytics;
  late AuthSessionTelemetry telemetry;
  late List<CoreLogEntry> entries;
  late List<CoreAnalyticsEvent> events;

  setUp(() {
    keeper = AuthSessionKeeper()
      ..createSessionState(AuthTestStateAdapters.riverpod);
    logger = CoreAppLogger();
    analytics = CoreAnalytics();
    entries = [];
    events = [];
    logger.entries.listen(entries.add);
    analytics.events.listen(events.add);
    telemetry = AuthSessionTelemetry(
      keeper: keeper,
      logger: logger,
      analytics: analytics,
    )..start();
  });

  tearDown(() async {
    await telemetry.stop();
    await logger.dispose();
    await analytics.dispose();
  });

  Future<void> report(AuthSessionEvent event) async {
    keeper.record(event);
    await pumpEventQueue();
  }

  String describeLog(CoreLogEntry entry) =>
      '${entry.level.name} ${entry.message} ${entry.context}';

  String describeEvent(CoreAnalyticsEvent event) =>
      '${event.name} ${event.properties}';

  final cases = <String, (AuthSessionEvent, List<String>, List<String>)>{
    'a restore that found a session': (
      const AuthSessionRestoredEvent(signedIn: true),
      ['info Session restored {signedIn: true}'],
      [],
    ),
    'a restore that found none': (
      const AuthSessionRestoredEvent(signedIn: false),
      ['info Session restored {signedIn: false}'],
      [],
    ),
    'a sign-in': (
      const AuthSignedInEvent(),
      ['info Signed in {}'],
      ['auth_sign_in_succeeded {}'],
    ),
    'a sign-in exception': (
      const AuthSignInExceptionEvent(AuthExceptionType.invalidCredentials),
      [],
      ['auth_sign_in_failed {exception_type: invalidCredentials}'],
    ),
    'a renewal with rotation': (
      const AuthTokensRenewedEvent(refreshTokenRotated: true),
      ['debug Access token renewed {refreshTokenRotated: true}'],
      [],
    ),
    'a discarded late renewal': (
      const AuthLateRenewalDiscardedEvent(),
      ['info Late renewal discarded {}'],
      [],
    ),
    'a sign-out': (
      const AuthSessionEndedEvent(AuthSessionEndReason.signedOut),
      ['info Session ended {reason: signedOut}'],
      ['auth_session_ended {reason: signed_out}'],
    ),
    'an expiry': (
      const AuthSessionEndedEvent(AuthSessionEndReason.expired),
      ['info Session ended {reason: expired}'],
      ['auth_session_ended {reason: expired}'],
    ),
    'a rejection': (
      const AuthSessionEndedEvent(AuthSessionEndReason.rejected),
      ['info Session ended {reason: rejected}'],
      ['auth_session_ended {reason: rejected}'],
    ),
  };

  for (final MapEntry(key: name, value: (event, logs, analyticsEvents))
      in cases.entries) {
    group('Given $name', () {
      test('When it is reported, '
          'Then exactly its logs and analytics events are recorded', () async {
        // Given
        // When
        await report(event);
        // Then
        expect(entries.map(describeLog), logs);
        expect(events.map(describeEvent), analyticsEvents);
        expect(events.every((event) => !event.isScreenView), isTrue);
      });
    });
  }

  group('Given the telemetry is stopped', () {
    test('When an event is reported, Then nothing is recorded', () async {
      // Given
      await telemetry.stop();
      // When
      await report(const AuthSignedInEvent());
      // Then
      expect(entries, isEmpty);
      expect(events, isEmpty);
    });
  });
}
