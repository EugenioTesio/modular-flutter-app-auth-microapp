// Feature: Accessible sign-in screen
import 'package:auth_microapp/auth_microapp.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_test_host.dart';
import '../../support/data_source_variants.dart';

void main() {
  AuthDataSourceVariants.forEach((variant) {
    final usernameField = find.byType(EditableText).at(0);
    final passwordField = find.byType(EditableText).at(1);
    final signInAction = find.widgetWithText(DsButton, 'Sign in');

    Future<void> fill(WidgetTester tester) async {
      final valid = variant.validCredentials;
      await tester.enterText(usernameField, valid.username);
      await tester.enterText(passwordField, valid.password);
    }

    const invalidMessage = 'The username or password is incorrect.';

    // A live region is what TalkBack and VoiceOver read when the message
    // appears, so the screen announces nothing itself.
    Finder liveRegionAround(String text) => find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && (widget.properties.liveRegion ?? false),
      ),
    );

    List<String> recordAnnouncements(WidgetTester tester) {
      final announcements = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, (
          message,
        ) async {
          if (message case {
            'type': 'announce',
            'data': {'message': final String text},
          }) {
            announcements.add(text);
          }
          return null;
        });
      addTearDown(
        () => messenger.setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
      );
      return announcements;
    }

    Future<void> expectMeetsGuidelines(
      WidgetTester tester,
      String state,
    ) async {
      for (final guideline in [
        androidTapTargetGuideline,
        iOSTapTargetGuideline,
        labeledTapTargetGuideline,
        textContrastGuideline,
      ]) {
        await expectLater(
          tester,
          meetsGuideline(guideline),
          reason: '${guideline.description} ($state)',
        );
      }
    }

    group('Given the sign-in screen', () {
      testWidgets('When it is idle, '
          'Then it meets the tap target, label, and contrast guidelines', (
        tester,
      ) async {
        // Given
        final semantics = tester.ensureSemantics();
        // When
        await AuthTestHost.start(tester, dataSource: variant.create());
        // Then
        await expectMeetsGuidelines(tester, 'idle');
        semantics.dispose();
      });

      testWidgets('When it shows a message and field messages, '
          'Then it meets the tap target, label, and contrast guidelines', (
        tester,
      ) async {
        // Given
        final semantics = tester.ensureSemantics();
        final source = variant.create()
          ..answerSignIn(
            const Err(AuthException(type: AuthExceptionType.unreachable)),
          );
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        await tester.tap(signInAction);
        await tester.pumpAndSettle();
        await tester.enterText(passwordField, '');
        await tester.tap(signInAction);
        await tester.pumpAndSettle();
        // When
        expect(find.text("Couldn't sign in"), findsOneWidget);
        expect(find.text('Enter your password.'), findsOneWidget);
        // Then
        await expectMeetsGuidelines(tester, 'error');
        semantics.dispose();
      });

      testWidgets('When it is submitting, '
          'Then it meets the tap target, label, and contrast guidelines', (
        tester,
      ) async {
        // Given
        final semantics = tester.ensureSemantics();
        final source = variant.create();
        final answer = source.holdSignIn();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        // When
        await tester.tap(signInAction);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Then
        await expectMeetsGuidelines(tester, 'submitting');
        answer.complete();
        await tester.pumpAndSettle();
        semantics.dispose();
      });

      testWidgets('When a sign-in answers with an exception, '
          'Then its message sits in a live region, and nothing else '
          'announces it', (tester) async {
        // Given
        final semantics = tester.ensureSemantics();
        final announcements = recordAnnouncements(tester);
        final source = variant.create()
          ..answerSignIn(
            const Err(
              AuthException(type: AuthExceptionType.invalidCredentials),
            ),
          );
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        // When
        await tester.tap(signInAction);
        await tester.pumpAndSettle();
        // Then
        expect(find.text(invalidMessage), findsOneWidget);
        expect(liveRegionAround(invalidMessage), findsOneWidget);
        expect(announcements, isEmpty);
        semantics.dispose();
      });

      testWidgets('When a second attempt fails the same way, '
          'Then the message leaves while it runs, and comes back as a new '
          'live region', (tester) async {
        // Given
        final semantics = tester.ensureSemantics();
        final announcements = recordAnnouncements(tester);
        final source = variant.create()
          ..answerSignIn(
            const Err(
              AuthException(type: AuthExceptionType.invalidCredentials),
            ),
          );
        final secondAnswer = source.answerSignInLater();
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        await tester.tap(signInAction);
        await tester.pumpAndSettle();
        final firstNode = tester.getSemantics(find.text(invalidMessage));
        // When
        await fill(tester);
        await tester.tap(signInAction);
        await tester.pump();
        final whileRunning = find.text(invalidMessage).evaluate().length;
        secondAnswer.complete(
          const Err(AuthException(type: AuthExceptionType.invalidCredentials)),
        );
        await tester.pumpAndSettle();
        // Then
        expect(whileRunning, 0);
        expect(find.text(invalidMessage), findsOneWidget);
        expect(liveRegionAround(invalidMessage), findsOneWidget);
        final secondNode = tester.getSemantics(find.text(invalidMessage));
        expect(secondNode.id, isNot(firstNode.id));
        expect(announcements, isEmpty);
        semantics.dispose();
      });

      testWidgets('When text is at 2x on a 320 x 568 screen, '
          'Then nothing overflows and every control can be scrolled to', (
        tester,
      ) async {
        // Given
        tester.view
          ..physicalSize = const Size(320, 568)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final source = variant.create()
          ..answerSignIn(
            const Err(AuthException(type: AuthExceptionType.accountLocked)),
          );
        // When
        await AuthTestHost.start(tester, dataSource: source);
        await fill(tester);
        await tester.tap(signInAction);
        await tester.pumpAndSettle();
        // Then
        expect(tester.takeException(), isNull);
        for (final control in [
          find.text("Couldn't sign in"),
          usernameField,
          passwordField,
          find.text('Show password'),
          signInAction,
        ]) {
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          final rect = tester.getRect(control);
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(568));
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('When a password manager reads the form, '
          'Then both fields carry their autofill hints in one autofill group', (
        tester,
      ) async {
        // Given
        // When
        await AuthTestHost.start(tester, dataSource: variant.create());
        // Then
        final username = tester.widget<EditableText>(usernameField);
        final password = tester.widget<EditableText>(passwordField);
        expect(username.autofillHints, [AutofillHints.username]);
        expect(password.autofillHints, [AutofillHints.password]);
        for (final field in [usernameField, passwordField]) {
          expect(
            find.ancestor(of: field, matching: find.byType(AutofillGroup)),
            findsOneWidget,
          );
        }
      });
    });
  });
}
