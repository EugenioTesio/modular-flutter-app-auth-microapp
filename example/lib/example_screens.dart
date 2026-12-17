import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

/// Builders of the example's own screens, which Core shows when no route
/// matches or when startup fails.
///
/// Core has no texts of its own, so the example gives these, in English.
abstract final class ExampleScreens {
  /// Returns the "Page not found" screen for [location].
  ///
  /// Parameters:
  /// * [context] - The context Core builds the screen in.
  /// * [location] - The location that was requested.
  static Widget notFound(BuildContext context, Uri location) =>
      ExampleNotFoundScreen(location: location);

  /// Returns the "The app couldn't start" screen.
  ///
  /// Parameters:
  /// * [context] - The context Core builds the screen in.
  /// * [details] - Optional details of what stopped startup; Core gives
  ///   them in non-release builds only.
  /// * [retry] - Starts the app again.
  static Widget startupFailed(
    BuildContext context,
    String? details,
    VoidCallback retry,
  ) => ExampleStartupFailedScreen(details: details, retry: retry);
}

/// Screen that says no page matches the requested location.
final class ExampleNotFoundScreen extends StatelessWidget {
  /// Creates the screen.
  ///
  /// Parameters:
  /// * [location] - The location that was requested.
  const ExampleNotFoundScreen({required this.location, super.key});

  /// Location that was requested.
  final Uri location;

  @override
  Widget build(BuildContext context) => DsPageScaffold(
    title: 'Page not found',
    body: DsEmptyState(
      title: 'Page not found',
      message: 'Nothing is at $location.',
    ),
  );
}

/// Screen that says the app couldn't start, with a way to try again.
final class ExampleStartupFailedScreen extends StatelessWidget {
  /// Creates the screen.
  ///
  /// Parameters:
  /// * [details] - Optional details of what stopped startup.
  /// * [retry] - Starts the app again.
  const ExampleStartupFailedScreen({
    required this.details,
    required this.retry,
    super.key,
  });

  /// Optional details of what stopped startup; `null` in release builds.
  final String? details;

  /// Starts the app again.
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final details = this.details;
    return DsPageScaffold(
      title: "The app couldn't start",
      primaryAction: DsButton(label: 'Try again', onPressed: retry),
      body: details == null
          ? const SizedBox.shrink()
          : SingleChildScrollView(child: Text(details)),
    );
  }
}
