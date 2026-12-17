// Feature: Sign-in screen
import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:auth_microapp/src/presentation/sign_in/auth_sign_in_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_probe_micro_app.dart';
import '../../support/auth_test_host.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    final usernameField = find.byType(EditableText).at(0);
    final passwordField = find.byType(EditableText).at(1);
    final signInAction = find.widgetWithText(DsButton, 'Sign in');

    Future<void> fill(
      WidgetTester tester, {
      String? username,
      String? password,
    }) async {
      final valid = variant.validCredentials;
      await tester.enterText(usernameField, username ?? valid.username);
      await tester.enterText(passwordField, password ?? valid.password);
    }

    Future<void> submit(WidgetTester tester) async {
      await tester.tap(signInAction);
      await tester.pumpAndSettle();
    }

    String textOf(WidgetTester tester, Finder field) =>
        tester.widget<EditableText>(field).controller.text;

    group('Given the sign-in screen', () {
      testWidgets('When the user submits with both fields empty, '
          'Then nothing is sent and each field shows its message', (
        tester,
      ) async {
        // Given
        final source = variant.create();
        await AuthTestHost.start(tester, dataSource: source);
        // When
        await submit(tester);
        // Then
        expect(source.signInCalls, isEmpty);
        expect(find.text('Enter your username.'), findsOneWidget);
        expect(find.text('Enter your password.'), findsOneWidget);
      });

      testWidgets('When the username is only spaces, '
          'Then nothing is sent and only the username shows its message', (
        tester,
      ) async {
        // Given
        final source = variant.create();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester, username: '   ');
        // When
        await submit(tester);
        // Then
        expect(source.signInCalls, isEmpty);
        expect(find.text('Enter your username.'), findsOneWidget);
        expect(find.text('Enter your password.'), findsNothing);
      });

      testWidgets('When the user submits a padded username and a long, '
          'non-Latin password, '
          'Then the username is sent trimmed and the password as typed', (
        tester,
      ) async {
        // Given
        final source = variant.create();
        await AuthTestHost.start(tester, dataSource: source);
        final password = 'пароль-密码-${'x' * 200}';
        await fill(tester, username: '  ünïcødé-用户  ', password: password);
        // When
        await submit(tester);
        // Then
        expect(source.signInCalls, [
          AuthCredentials(username: 'ünïcødé-用户', password: password),
        ]);
      });

      testWidgets('When the user taps sign in again while signing in, '
          'Then only one sign-in is sent, and the action is disabled', (
        tester,
      ) async {
        // Given
        final source = variant.create();
        final answer = source.holdSignIn();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        // When
        await tester.tap(signInAction);
        await tester.pump();
        await tester.tap(signInAction, warnIfMissed: false);
        await tester.pump();
        // Then
        expect(source.signInCalls, hasLength(1));
        expect(tester.widget<DsButton>(signInAction).onPressed, isNull);
        expect(tester.widget<DsButton>(signInAction).isLoading, isTrue);
        answer.complete();
        await tester.pumpAndSettle();
      });

      testWidgets('When the sign-in succeeds, '
          'Then Core\'s guard leaves the screen for the requested route, and '
          'the password controller is cleared', (tester) async {
        // Given
        await AuthTestHost.start(tester, dataSource: variant.create());
        await fill(tester);
        final password = tester.widget<EditableText>(passwordField).controller;
        // When
        await submit(tester);
        // Then
        expect(find.byType(AuthSignInScreen), findsNothing);
        expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
        expect(password.text, isEmpty);
      });

      for (final (type, message, keepsPassword) in [
        (
          AuthExceptionType.invalidCredentials,
          'The username or password is incorrect.',
          false,
        ),
        (
          AuthExceptionType.accountLocked,
          'This account is locked. Contact support to unlock it.',
          false,
        ),
        (
          AuthExceptionType.unreachable,
          "Can't reach the server. Check your connection and try again.",
          true,
        ),
        (
          AuthExceptionType.backendError,
          'Something went wrong. Try again.',
          true,
        ),
        (
          AuthExceptionType.tokenRejected,
          'Something went wrong. Try again.',
          true,
        ),
      ]) {
        testWidgets('When the backend answers ${type.name}, '
            'Then the screen shows its message, keeps the username, and '
            '${keepsPassword ? 'keeps' : 'clears'} the password', (
          tester,
        ) async {
          // Given
          final source = variant.create();
          final credentials = variant.credentialsAnswering(source, type);
          await AuthTestHost.start(tester, dataSource: source);
          await fill(
            tester,
            username: credentials.username,
            password: credentials.password,
          );
          // When
          await submit(tester);
          // Then
          expect(find.text("Couldn't sign in"), findsOneWidget);
          expect(find.text(message), findsOneWidget);
          expect(textOf(tester, usernameField), credentials.username);
          expect(
            textOf(tester, passwordField),
            keepsPassword ? credentials.password : '',
          );
          expect(find.byType(AuthSignInScreen), findsOneWidget);
        });
      }

      testWidgets('When the user submits again after a message, '
          'Then the message clears while the new sign-in is sent', (
        tester,
      ) async {
        // Given
        final source = variant.create()
          ..answerSignIn(
            const Err(AuthException(type: AuthExceptionType.unreachable)),
          );
        final answer = source.holdSignIn();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        await submit(tester);
        // When
        await tester.tap(signInAction);
        await tester.pump();
        // Then
        expect(find.text("Couldn't sign in"), findsNothing);
        answer.complete();
        await tester.pumpAndSettle();
      });

      testWidgets('When the user changes a field that shows a message, '
          'Then that field\'s message clears and the other stays', (
        tester,
      ) async {
        // Given
        await AuthTestHost.start(tester, dataSource: variant.create());
        await submit(tester);
        // When
        await tester.enterText(usernameField, 't');
        await tester.pump();
        // Then
        expect(find.text('Enter your username.'), findsNothing);
        expect(find.text('Enter your password.'), findsOneWidget);
      });

      testWidgets('When the user taps the show or hide control, '
          'Then the password shows or hides, and the label says what comes '
          'next', (tester) async {
        // Given
        await AuthTestHost.start(tester, dataSource: variant.create());
        expect(tester.widget<EditableText>(passwordField).obscureText, isTrue);
        // When
        await tester.tap(find.text('Show password'));
        await tester.pump();
        // Then
        expect(tester.widget<EditableText>(passwordField).obscureText, isFalse);
        expect(find.text('Hide password'), findsOneWidget);
        // When
        await tester.tap(find.text('Hide password'));
        await tester.pump();
        // Then
        expect(tester.widget<EditableText>(passwordField).obscureText, isTrue);
        expect(find.text('Show password'), findsOneWidget);
      });

      testWidgets('When the app goes to the background during a sign-in, '
          'Then the sign-in still finishes, and the user is signed in', (
        tester,
      ) async {
        // Given
        final source = variant.create();
        final answer = source.holdSignIn();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        await tester.tap(signInAction);
        await tester.pump();
        // When
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        answer.complete();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        // Then
        expect(find.text(AuthProbeMicroApp.homeTitle), findsOneWidget);
      });
    });
  });
}
