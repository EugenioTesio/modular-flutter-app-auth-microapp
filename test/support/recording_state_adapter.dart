import 'package:foundations/foundations.dart';

/// State adapter that makes its stores with another adapter, and keeps the
/// initial value of each store it made, so a test sees who made a store with
/// the host's adapter.
final class RecordingStateAdapter implements StateAdapter {
  /// Creates a recording adapter.
  ///
  /// Parameters:
  /// * `inner` - The adapter that makes the stores.
  RecordingStateAdapter(this._inner);

  final StateAdapter _inner;

  /// Initial values of the stores made, in order.
  final List<Object?> initialValues = [];

  @override
  StateStore<S> create<S>(S initial) {
    initialValues.add(initial);
    return _inner.create(initial);
  }
}
