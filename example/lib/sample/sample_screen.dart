import 'package:core/core.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

/// Screen "Signed in", which shows who is signed in and follows the
/// session's changes.
final class SampleScreen extends StatelessWidget {
  /// Creates the screen.
  ///
  /// Parameters:
  /// * [session] - The sample micro app's session context.
  const SampleScreen({required this.session, super.key});

  /// Session context the screen reads and follows.
  final SessionContext session;

  @override
  Widget build(BuildContext context) => DsPageScaffold(
    title: 'Signed in',
    body: StreamBuilder<SessionState>(
      initialData: session.current,
      stream: session.changes,
      builder: (context, snapshot) =>
          SampleIdentityView(state: snapshot.data ?? session.current),
    ),
  );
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
