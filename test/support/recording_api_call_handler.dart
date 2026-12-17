// Fakes of the handlers Core gives an API call interceptor: they record the
// decision instead of acting on it.
import 'package:core/core.dart';

/// Decision an interceptor gave through a handler.
enum RecordedApiCallDecision {
  /// The call or the exception goes on.
  next,

  /// The caller gets a response.
  resolve,

  /// The call stops with an exception.
  reject,

  /// The call is sent again.
  retry,
}

/// Handler for `onRequest` that records each decision with its value.
final class RecordingApiCallRequestHandler implements ApiCallRequestHandler {
  /// Every decision, in order, with the call, response, or exception given.
  final List<(RecordedApiCallDecision, Object)> decisions = [];

  /// The single decision as a result: `next` is `Ok`, and `reject` is `Err`
  /// with its exception.
  ///
  /// Throws a [StateError] for anything else, such as no decision or two.
  Result<void, ApiException> get result => switch (decisions) {
    [(RecordedApiCallDecision.next, _)] => const Ok(null),
    [(RecordedApiCallDecision.reject, final ApiException exception)] => Err(
      exception,
    ),
    _ => throw StateError('Expected one next or reject, got $decisions'),
  };

  @override
  void next(ApiCall call) =>
      decisions.add((RecordedApiCallDecision.next, call));

  @override
  void resolve(ApiResponse response) =>
      decisions.add((RecordedApiCallDecision.resolve, response));

  @override
  void reject(ApiException exception) =>
      decisions.add((RecordedApiCallDecision.reject, exception));
}

/// Handler for `onError` that records each decision with its value.
final class RecordingApiCallErrorHandler implements ApiCallErrorHandler {
  /// Every decision, in order, with the exception or response given; a
  /// retry has none.
  final List<(RecordedApiCallDecision, Object?)> decisions = [];

  /// The single decision.
  ///
  /// Throws a [StateError] when there is none, or more than one.
  RecordedApiCallDecision get decision => switch (decisions) {
    [(final decision, _)] => decision,
    _ => throw StateError('Expected one decision, got $decisions'),
  };

  @override
  void next(ApiException exception) =>
      decisions.add((RecordedApiCallDecision.next, exception));

  @override
  void resolve(ApiResponse response) =>
      decisions.add((RecordedApiCallDecision.resolve, response));

  @override
  void reject(ApiException exception) =>
      decisions.add((RecordedApiCallDecision.reject, exception));

  @override
  void retry() => decisions.add((RecordedApiCallDecision.retry, null));
}
