import 'package:core/core.dart';

/// Text of everything a recorded output holds, for the privacy checks.
///
/// Core's [CoreLogEntry], [CoreAnalyticsEvent], and [CoreCrashReport] don't
/// override `toString`, so a search over their `toString` finds nothing,
/// whatever they hold. Search this text instead.
abstract final class RecordedOutput {
  /// Returns every output's text, one per line.
  ///
  /// Parameters:
  /// * [outputs] - Core's recorded outputs, and any value whose own
  ///   `toString` is what a reader would see.
  static String textOf(Iterable<Object?> outputs) =>
      outputs.map(_describe).join('\n');

  static String _describe(Object? output) => switch (output) {
    CoreLogEntry() =>
      'log ${output.level.name}: ${output.message} ${output.error} '
          '${output.stackTrace} ${output.context}',
    CoreAnalyticsEvent() => 'analytics: ${output.name} ${output.properties}',
    CoreCrashReport() =>
      'crash: ${output.error} ${output.reason} ${output.stackTrace} '
          '${output.context}',
    InterModuleCommunicationResponse() =>
      'answer: ${output.statusCode} ${output.data} ${output.errorCode}',
    _ => '$output',
  };
}
