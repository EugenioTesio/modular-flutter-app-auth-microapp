import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

/// Screen "Signed in", which shows who is signed in, follows the session's
/// changes, sends a test call through Core's API client, and signs out.
///
/// It signs out as any micro app does, by requesting the auth micro app's
/// endpoint. Core's guard then opens the sign-in screen.
final class SampleScreen extends StatelessWidget {
  /// Creates the screen.
  ///
  /// Parameters:
  /// * [session] - The sample micro app's session context.
  /// * [apiClient] - The sample micro app's API client.
  /// * [communication] - The sample micro app's inter-module communication.
  const SampleScreen({
    required this.session,
    required this.apiClient,
    required this.communication,
    super.key,
  });

  /// Label of the sign-out action.
  static const String signOutLabel = 'Sign out';

  /// Endpoint the sign-out action requests.
  static const InterModuleEndpoint signOutEndpoint = InterModuleEndpoint(
    url: '/auth/v1/sign-out',
  );

  /// Session context the screen reads and follows.
  final SessionContext session;

  /// API client the test call goes through.
  final ApiClient apiClient;

  /// Inter-module communication the sign-out request goes through.
  final InterModuleCommunication communication;

  void _signOut() =>
      unawaited(communication.request(endpoint: signOutEndpoint));

  @override
  Widget build(BuildContext context) => DsPageScaffold(
    title: 'Signed in',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StreamBuilder<SessionState>(
          initialData: session.current,
          stream: session.changes,
          builder: (context, snapshot) =>
              SampleIdentityView(state: snapshot.data ?? session.current),
        ),
        const DsGap(DsSpacingStep.lg),
        SampleTestCallView(apiClient: apiClient),
        const DsGap(DsSpacingStep.sm),
        DsButton(
          label: signOutLabel,
          variant: DsButtonVariant.tertiary,
          onPressed: _signOut,
        ),
      ],
    ),
  );
}

/// View with a "Send a test call" action, which sends `GET /me` through
/// Core's API client and shows the status code, or the type of the
/// exception that stopped the call.
final class SampleTestCallView extends StatefulWidget {
  /// Creates the view.
  ///
  /// Parameters:
  /// * [apiClient] - The API client the call goes through.
  const SampleTestCallView({required this.apiClient, super.key});

  /// Label of the action.
  static const String actionLabel = 'Send a test call';

  /// Request the action sends.
  static const ApiRequest request = ApiRequest(
    method: ApiMethod.get,
    path: '/me',
  );

  /// API client the call goes through.
  final ApiClient apiClient;

  @override
  State<SampleTestCallView> createState() => _SampleTestCallViewState();
}

final class _SampleTestCallViewState extends State<SampleTestCallView> {
  bool _isSending = false;
  String? _outcome;

  Future<void> _send() async {
    setState(() => _isSending = true);
    final result = await widget.apiClient.send(SampleTestCallView.request);
    if (!mounted) return;
    final outcome = switch (result) {
      Ok(value: final response) => 'Status ${response.statusCode}',
      Err(:final exception) => exception.type.name,
    };
    setState(() {
      _isSending = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DsButton(
          label: SampleTestCallView.actionLabel,
          variant: DsButtonVariant.secondary,
          isLoading: _isSending,
          onPressed: _isSending ? null : _send,
        ),
        if (outcome != null) ...[
          const DsGap(DsSpacingStep.sm),
          Text(outcome, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    );
  }
}

/// View of the signed-in user: the display name and the email, or the
/// generic label "Signed-in user" when there is neither.
///
/// It never shows the user id, which is opaque.
final class SampleIdentityView extends StatelessWidget {
  /// Creates the view.
  ///
  /// Parameters:
  /// * [state] - The session state to show.
  const SampleIdentityView({required this.state, super.key});

  /// Text shown when the identity has neither a display name nor an email.
  static const String genericLabel = 'Signed-in user';

  /// Session state to show; nothing shows while signed out.
  final SessionState state;

  @override
  Widget build(BuildContext context) {
    final identity = switch (state) {
      Authenticated(:final identity) => identity,
      Unauthenticated() => null,
    };
    if (identity == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final displayName = identity.displayName;
    final email = identity.email;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (displayName == null && email == null)
          Text(genericLabel, style: textTheme.titleMedium),
        if (displayName != null)
          Text(displayName, style: textTheme.titleMedium),
        if (email != null) Text(email, style: textTheme.bodyMedium),
      ],
    );
  }
}
