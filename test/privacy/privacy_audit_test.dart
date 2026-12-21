// Feature: No password, token, or username in anything the app records
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/data/local/auth_session_local_store.dart';
import 'package:auth_microapp/src/presentation/sign_in/auth_sign_in_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_probe_micro_app.dart';
import '../support/auth_test_host.dart';
import '../support/auth_test_sessions.dart';
import '../support/auth_test_store.dart';
import '../support/controlled_clock.dart';
import '../support/data_source_variants.dart';
import '../support/recorded_output.dart';
import '../support/scripted_remote_data_source.dart';

/// Journey on the real Core over the demo data source, and everything it
/// recorded.
final class _Audit {
  _Audit._(this._tester);

  static const String adaPassword = 'demo-pass-1';
  static const String gracePassword = 'demo-pass-2';

  final WidgetTester _tester;
  final ControlledClock clock = ControlledClock();
  final AuthTestStore store = AuthTestStore();
  late final ScriptedRemoteDataSource source = AuthDataSourceVariant.demo
      .create(now: clock.now);
  late final AuthMicroApp auth = AuthMicroApp(now: clock.now);
  late final AuthTestHost host;

  final List<SessionState> _states = [];
  final List<Object?> _answers = [];
  final Set<String> _messages = {};
  final Set<String> _usernames = {};
  final Set<String> _secrets = {
    adaPassword,
    gracePassword,
    AuthTestSessions.adaAccessToken,
    AuthTestSessions.adaRefreshToken,
  };

  /// Starts the host, with [stored] as the stored session's value.
  static Future<_Audit> start(WidgetTester tester, {String? stored}) async {
    final audit = _Audit._(tester);
    if (stored != null) audit.store.values[AuthSessionLocalStore.key] = stored;
    final subscription = audit.auth.sessionChanges.listen(audit._states.add);
    addTearDown(subscription.cancel);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        audit._messages.add('$message');
        return null;
      },
    );
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        null,
      ),
    );
    audit.host = await AuthTestHost.start(
      tester,
      auth: audit.auth,
      store: audit.store,
      dataSource: audit.source,
    );
    audit._readScreen();
    return audit;
  }

  Iterable<String> get logMessages => host.logs.map((entry) => entry.message);

  Future<void> signIn(String username, String password) async {
    _usernames.add(username);
    _secrets.add(password);
    await _tester.enterText(find.byType(EditableText).at(0), username);
    await _tester.enterText(find.byType(EditableText).at(1), password);
    await _tester.tap(find.widgetWithText(DsButton, 'Sign in'));
    await _tester.pump();
    _readScreen();
    await settle();
  }

  /// Runs [action] to its end, then settles.
  ///
  /// Core's network replies arrive on the real event loop, and everything
  /// else runs in the test's fake time, so it alternates a turn of each, as
  /// [AuthTestHost] does to start Core.
  Future<void> run(Future<void> Function() action) async {
    var isDone = false;
    unawaited(action().whenComplete(() => isDone = true));
    for (var turn = 0; turn < 500 && !isDone; turn++) {
      await _tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await _tester.pump(const Duration(milliseconds: 1));
    }
    if (!isDone) fail('The journey did not finish within 500 turns');
    await settle();
  }

  /// Sends a call from the probe, and keeps its result.
  Future<Result<ApiResponse, ApiException>> call() async {
    final result = await host.probe.context.apiClient.send(
      const ApiRequest(method: ApiMethod.get, path: '/me'),
    );
    _answers.add(result);
    if (result case Err(:final exception)) _answers.add(exception);
    return result;
  }

  /// Requests the sign-out endpoint from the probe, and keeps its answer.
  Future<void> signOut() async {
    final answer = await host.probe.context.communication.request(
      endpoint: const InterModuleEndpoint(url: '/auth/v1/sign-out'),
    );
    _answers.add(answer);
  }

  Future<void> settle() async {
    await _tester.pumpAndSettle();
    _readScreen();
  }

  // What the user typed is in the fields, which aren't RichText.
  void _readScreen() {
    for (final text in _tester.widgetList<RichText>(find.byType(RichText))) {
      _messages.add(text.text.toPlainText());
    }
  }

  /// Secrets and typed usernames that some recorded output holds.
  ///
  /// The session states carry the identity by design, so usernames aren't
  /// searched there.
  List<String> leaks() {
    final outputs = RecordedOutput.textOf([
      ...host.logs,
      ...host.analyticsEvents,
      ...host.crashReports,
      ...host.startupExceptions,
      ..._answers,
      ..._messages,
    ]);
    final everything = '$outputs\n${RecordedOutput.textOf(_states)}';
    final secrets = {
      ..._secrets,
      for (final answer in source.tokenAnswers) ...[
        answer.accessToken,
        ?answer.refreshToken,
      ],
    };
    return [
      for (final secret in secrets)
        if (everything.contains(secret)) 'secret: $secret',
      if (RegExp('demo-[ar]t-').hasMatch(everything)) 'a demo token',
      for (final username in _usernames)
        if (RegExp(
          '\\b${RegExp.escape(username)}\\b',
          caseSensitive: false,
        ).hasMatch(outputs))
          'username: $username',
    ];
  }
}

void main() {
  group('Given the sign-in screen', () {
    for (final (username, password, outcome) in [
      ('ada', 'wrong-pass', 'The username or password is incorrect.'),
      (
        'demo.locked',
        _Audit.adaPassword,
        'This account is locked. Contact support to unlock it.',
      ),
      (
        'demo.offline',
        _Audit.adaPassword,
        "Can't reach the server. Check your connection and try again.",
      ),
      ('demo.error', _Audit.adaPassword, 'Something went wrong. Try again.'),
    ]) {
      testWidgets('When $username signs in and gets "$outcome", '
          'Then nothing recorded holds the password or the username', (
        tester,
      ) async {
        // Given
        final audit = await _Audit.start(tester);
        // When
        await audit.signIn(username, password);
        // Then
        expect(find.text(outcome), findsOneWidget);
        expect(audit.host.analyticsEvents, isNotEmpty);
        expect(audit.leaks(), isEmpty);
      });
    }

    testWidgets('When the data source throws an error that holds the '
        'credentials, Then nothing recorded holds them', (tester) async {
      // Given
      final audit = await _Audit.start(tester);
      audit.source.throwOnSignIn(StateError('ada ${_Audit.adaPassword}'));
      // When
      await audit.signIn('ada', _Audit.adaPassword);
      // Then
      expect(find.text('Something went wrong. Try again.'), findsOneWidget);
      expect(audit.leaks(), isEmpty);
    });

    testWidgets('When ada signs in, signs out, and grace signs in, '
        'Then nothing recorded holds a password, a token, or a username', (
      tester,
    ) async {
      // Given
      final audit = await _Audit.start(tester);
      // When
      await audit.signIn('ada', _Audit.adaPassword);
      await audit.run(audit.signOut);
      await audit.signIn('grace', _Audit.gracePassword);
      // Then
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      expect(audit.source.tokenAnswers, hasLength(2));
      expect(audit.source.revokeCalls, hasLength(1));
      expect(audit.logMessages, containsAll(['Signed in', 'Session ended']));
      expect(audit.leaks(), isEmpty);
    });

    testWidgets("When the session can't be stored, "
        'Then the warning and the crash report hold no secret', (tester) async {
      // Given
      final audit = await _Audit.start(tester);
      audit.store.failWritesWith = StorageExceptionType.unwritable;
      // When
      await audit.signIn('ada', _Audit.adaPassword);
      // Then
      expect(audit.logMessages, contains('Session not stored'));
      expect(audit.host.crashReports, hasLength(1));
      expect(audit.leaks(), isEmpty);
    });
  });

  group('Given ada signed in on another micro app', () {
    Future<_Audit> signedIn(WidgetTester tester) async {
      final audit = await _Audit.start(tester);
      await audit.signIn('ada', _Audit.adaPassword);
      expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      return audit;
    }

    testWidgets('When a call renews and rotates the tokens, '
        'Then nothing recorded holds the old or the new ones', (tester) async {
      // Given
      final audit = await signedIn(tester);
      audit.clock.advance(const Duration(minutes: 14, seconds: 31));
      // When
      await audit.run(audit.call);
      // Then
      expect(audit.source.tokenAnswers, hasLength(2));
      expect(audit.logMessages, contains('Access token renewed'));
      expect(audit.leaks(), isEmpty);
    });

    testWidgets('When a renewal throws an error that holds the refresh '
        'token, Then nothing recorded holds it', (tester) async {
      // Given
      final audit = await signedIn(tester);
      final refreshToken = audit.source.tokenAnswers.single.refreshToken;
      audit.source.throwOnRenew(StateError('refresh $refreshToken'));
      audit.clock.advance(const Duration(minutes: 15));
      // When
      await audit.run(audit.call);
      // Then
      expect(audit.source.renewCalls, hasLength(1));
      expect(audit.leaks(), isEmpty);
    });

    testWidgets('When the user signs out while a renewal runs, '
        'Then nothing recorded holds the late tokens', (tester) async {
      // Given
      final audit = await signedIn(tester);
      audit.clock.advance(const Duration(minutes: 15));
      final hold = audit.source.holdRenew();
      // When
      await audit.run(() async {
        final call = audit.call();
        while (audit.source.renewCalls.isEmpty) {
          await Future<void>.delayed(Duration.zero);
        }
        await audit.signOut();
        hold.complete();
        await call;
      });
      // Then
      expect(audit.logMessages, contains('Late renewal discarded'));
      expect(audit.source.revokeCalls, hasLength(2));
      expect(audit.leaks(), isEmpty);
    });

    for (final (journey, act) in [
      ('the app resumes', (_Audit audit) => audit.auth.checkSessionExpiry()),
      ('a call is sent', (_Audit audit) => audit.call()),
    ]) {
      testWidgets('When $journey after the refresh token expired, '
          'Then nothing recorded holds a secret', (tester) async {
        // Given
        final audit = await signedIn(tester);
        audit.clock.advance(const Duration(days: 31));
        // When
        await audit.run(() => act(audit));
        // Then
        expect(find.byType(AuthSignInScreen), findsOneWidget);
        expect(audit.logMessages, contains('Session ended'));
        expect(audit.leaks(), isEmpty);
      });
    }

    for (final throws in [false, true]) {
      testWidgets('When the user signs out, the delete fails, and the '
          'revocation ${throws ? 'throws the tokens' : "doesn't succeed"}, '
          'Then the warnings hold no token', (tester) async {
        // Given
        final audit = await signedIn(tester);
        final tokens = audit.source.tokenAnswers.single;
        audit.store.failDeletesWith = StorageExceptionType.undeletable;
        if (throws) {
          audit.source.throwOnRevoke(
            StateError('${tokens.accessToken} ${tokens.refreshToken}'),
          );
        } else {
          audit.source.answerRevoke(
            const Err(AuthException(type: AuthExceptionType.unreachable)),
          );
        }
        // When
        await audit.run(audit.signOut);
        // Then
        expect(
          audit.logMessages,
          containsAll(['Session not deleted', 'Revocation failed']),
        );
        expect(audit.leaks(), isEmpty);
      });
    }

    testWidgets('When a log entry, a crash report, and an event do hold a '
        'secret, Then the audit finds each one', (tester) async {
      // Given
      final audit = await signedIn(tester);
      final tokens = audit.source.tokenAnswers.single;
      // When
      audit.host.logger.info('x', context: {'token': tokens.accessToken});
      await audit.host.crashReporter.recordError(
        StateError(_Audit.adaPassword),
        null,
      );
      await audit.host.analytics.logEvent('x', properties: {'user': 'ada'});
      await audit.settle();
      // Then
      expect(audit.leaks(), [
        'secret: ${_Audit.adaPassword}',
        'secret: ${tokens.accessToken}',
        'a demo token',
        'username: ada',
      ]);
    });
  });

  group('Given a stored session that is discarded at startup', () {
    final session = AuthTestSessions.ada(
      now: ControlledClock().now().subtract(const Duration(days: 31)),
    );
    for (final (cause, stored) in [
      ('unreadable', 'not json ${AuthTestSessions.adaRefreshToken}'),
      (
        'unknownFormat',
        jsonEncode({
          'version': 99,
          'access_token': AuthTestSessions.adaAccessToken,
        }),
      ),
      (
        'incomplete',
        jsonEncode({
          'version': 1,
          'access_token': AuthTestSessions.adaAccessToken,
          'refresh_token': AuthTestSessions.adaRefreshToken,
        }),
      ),
      ('expired', AuthTestSessions.stored(session)),
    ]) {
      testWidgets('When its cause is $cause, '
          'Then the warning names the cause and holds no stored value', (
        tester,
      ) async {
        // Given
        // When
        final audit = await _Audit.start(tester, stored: stored);
        // Then
        final warning = audit.host.logs.singleWhere(
          (entry) => entry.message == 'Stored session discarded',
        );
        expect(warning.context['cause'], cause);
        expect(audit.store.values, isEmpty);
        expect(audit.leaks(), isEmpty);
      });
    }
  });

  group('Given the source of the auth micro app', () {
    test('When it is searched for direct console output, '
        'Then there is none, so every line goes through Core', () {
      // Given
      final console = RegExp(
        r'''\b(?:print|debugPrint|debugPrintStack)\(|dart:developer|\bstd(?:out|err)\b''',
      );
      final files = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart')) file,
      ];
      // When
      final offending = [
        for (final file in files)
          if (console.hasMatch(file.readAsStringSync())) file.path,
      ];
      // Then
      expect(files, isNotEmpty);
      expect(offending, isEmpty);
    });
  });
}
