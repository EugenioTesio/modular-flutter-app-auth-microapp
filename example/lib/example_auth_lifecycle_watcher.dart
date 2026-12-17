import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:flutter/widgets.dart';

/// Widget that runs the auth micro app's expiry check each time the app
/// returns to the foreground.
///
/// Use this as the example's app wrapper, through [wrapperFor].
///
/// This is **not** `core_kit`'s watcher: it's the example's copy of it, so
/// the example shows the wiring by hand.
///
/// Built-in: an [AppLifecycleListener] calls [onResume] on each change to
/// `resumed`, without waiting for it. The child is never rebuilt, and the
/// listener is disposed with the widget.
///
/// Usage from a host:
/// ```dart
/// CoreConfiguration(
///   appWrappers: [ExampleAuthLifecycleWatcher.wrapperFor(auth)],
///   // …
/// );
/// ```
final class ExampleAuthLifecycleWatcher extends StatefulWidget {
  /// Creates a lifecycle watcher.
  ///
  /// Parameters:
  /// * [onResume] - Runs on each return to the foreground.
  /// * [child] - The app below the watcher.
  const ExampleAuthLifecycleWatcher({
    required this.onResume,
    required this.child,
    super.key,
  });

  /// Function that runs on each return to the foreground.
  final Future<void> Function() onResume;

  /// Widget below the watcher.
  final Widget child;

  /// Returns an app wrapper that runs [AuthMicroApp.checkSessionExpiry] of
  /// [auth] on each return to the foreground.
  ///
  /// Parameters:
  /// * [auth] - The auth micro app whose session is checked.
  static TransitionBuilder wrapperFor(AuthMicroApp auth) =>
      (context, child) => ExampleAuthLifecycleWatcher(
        onResume: auth.checkSessionExpiry,
        child: child ?? const SizedBox.shrink(),
      );

  @override
  State<ExampleAuthLifecycleWatcher> createState() =>
      _ExampleAuthLifecycleWatcherState();
}

final class _ExampleAuthLifecycleWatcherState
    extends State<ExampleAuthLifecycleWatcher> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () => unawaited(widget.onResume()),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
