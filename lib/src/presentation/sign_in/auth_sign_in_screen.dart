import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart'
    show TextCapitalization, TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';
import 'package:foundations/foundations.dart';

import '../../domain/entities/auth_credentials.dart';
import '../../exceptions/auth_exception.dart';
import '../../l10n/auth_localizations.dart';
import 'auth_sign_in_controller.dart';
import 'auth_sign_in_form_state.dart';

/// Screen where the user signs in with a username and a password.
///
/// Built from the Design System's components, so it follows the nearest
/// brand: a page titled "Sign in", the message of the last attempt, the two
/// fields inside an autofill group, a control that shows or hides the
/// password, and the sign-in action at the bottom.
///
/// It reads its state from [authSignInFormState], which a
/// `StateScope.group` above it owns. It never navigates: Core's guard leaves
/// the route once the session is signed in. The password controller is
/// cleared before it's disposed.
final class AuthSignInScreen extends StatefulWidget {
  /// Creates the sign-in screen.
  ///
  /// Parameters:
  /// * [signIn] - Sends the credentials, and answers with the outcome.
  const AuthSignInScreen({required this.signIn, super.key});

  /// Sends the credentials, and answers with the outcome.
  final Future<Result<void, AuthException>> Function(AuthCredentials) signIn;

  @override
  State<AuthSignInScreen> createState() => _AuthSignInScreenState();
}

final class _AuthSignInScreenState extends State<AuthSignInScreen> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  StateStore<AuthSignInFormState>? _store;
  AuthSignInController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.store(authSignInFormState);
    if (identical(store, _store)) return;
    _store = store;
    _controller = AuthSignInController(
      store: store,
      signIn: (credentials) => widget.signIn(credentials),
    );
  }

  @override
  void dispose() {
    _username.dispose();
    _password
      ..clear()
      ..dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final outcome = await _controller!.submit(
      username: _username.text,
      password: _password.text,
    );
    if (outcome == null || !mounted) return;
    if (outcome == AuthExceptionType.invalidCredentials ||
        outcome == AuthExceptionType.accountLocked) {
      _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AuthLocalizations.of(context);
    final controller = _controller!;
    return _store!.watch(
      (state) => DsPageScaffold(
        title: texts.signInTitle,
        primaryAction: DsButton(
          label: texts.signInAction,
          isLoading: state.isSubmitting,
          onPressed: state.isSubmitting ? null : _submit,
        ),
        body: SingleChildScrollView(
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.outcome case final outcome?) ...[
                  // DsInlineMessage is a live region, which TalkBack and
                  // VoiceOver read when it appears, so nothing else
                  // announces it: an announcement too made TalkBack read
                  // it twice. The controller removes the message while a
                  // sign-in runs, so each failed attempt's message is a new
                  // live region, and a repeated one is read again.
                  DsInlineMessage(
                    tone: DsFeedbackTone.error,
                    title: texts.errorTitle,
                    message: texts.signInError(outcome),
                  ),
                  const DsGap(DsSpacingStep.md),
                ],
                DsTextField(
                  label: texts.usernameLabel,
                  controller: _username,
                  errorText: state.usernameError == null
                      ? null
                      : texts.usernameRequired,
                  onChanged: (_) =>
                      controller.clearFieldError(AuthSignInField.username),
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.text,
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const DsGap(DsSpacingStep.md),
                DsTextField(
                  label: texts.passwordLabel,
                  controller: _password,
                  obscureText: !state.isPasswordVisible,
                  errorText: state.passwordError == null
                      ? null
                      : texts.passwordRequired,
                  onChanged: (_) =>
                      controller.clearFieldError(AuthSignInField.password),
                  onSubmitted: (_) => _submit(),
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const DsGap(DsSpacingStep.sm),
                DsButton(
                  label: state.isPasswordVisible
                      ? texts.passwordHide
                      : texts.passwordShow,
                  icon: state.isPasswordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  variant: DsButtonVariant.tertiary,
                  onPressed: controller.togglePasswordVisibility,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
