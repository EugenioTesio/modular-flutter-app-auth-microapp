import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart' show TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';
import 'package:foundations/foundations.dart';

import '../../l10n/auth_localizations.dart';

/// Screen where the user signs in with a username and a password.
///
/// Built from the Design System's components, so it follows the nearest
/// brand: a page titled "Sign in", the two fields inside an autofill group,
/// a control that shows or hides the password, and the sign-in action at
/// the bottom.
///
/// It never navigates: Core's guard leaves the route once the session is
/// signed in. The password controller is cleared before it's disposed.
final class AuthSignInScreen extends StatefulWidget {
  /// Creates the sign-in screen.
  const AuthSignInScreen({super.key});

  @override
  State<AuthSignInScreen> createState() => _AuthSignInScreenState();
}

final class _AuthSignInScreenState extends State<AuthSignInScreen> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _username.dispose();
    _password
      ..clear()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AuthLocalizations.of(context);
    return DsPageScaffold(
      title: texts.signInTitle,
      primaryAction: DsButton(label: texts.signInAction, onPressed: null),
      body: SingleChildScrollView(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DsTextField(
                label: texts.usernameLabel,
                controller: _username,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
              ),
              const DsGap(DsSpacingStep.md),
              DsTextField(
                label: texts.passwordLabel,
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
              ),
              const DsGap(DsSpacingStep.sm),
              DsButton(
                label: texts.passwordShow,
                icon: Icons.visibility_outlined,
                variant: DsButtonVariant.tertiary,
                onPressed: null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
