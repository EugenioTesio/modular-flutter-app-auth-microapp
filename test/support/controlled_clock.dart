/// Clock that a test moves by hand, so every expiry is exact.
///
/// Pass [now] wherever the auth micro app takes a `DateTime Function() now`.
/// Time is in UTC, and moves only when the test calls [advance].
final class ControlledClock {
  /// Creates a clock that starts at [start].
  ///
  /// Parameters:
  /// * [start] - Optional first instant; defaults to 1 January 2027,
  ///   09:00 UTC.
  ControlledClock({DateTime? start})
    : _now = (start ?? DateTime.utc(2027, 1, 1, 9)).toUtc();

  DateTime _now;

  /// Returns the current instant, in UTC.
  DateTime now() => _now;

  /// Moves the clock forward.
  ///
  /// Parameters:
  /// * [by] - How far to move.
  ///
  /// Throws an [ArgumentError] when [by] is negative.
  void advance(Duration by) {
    if (by.isNegative) {
      throw ArgumentError.value(by, 'by', 'must not be negative');
    }
    _now = _now.add(by);
  }
}
