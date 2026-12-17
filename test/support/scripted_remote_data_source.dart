import 'dart:async';

import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:foundations/foundations.dart';

/// Test-only [AuthRemoteDataSource] whose answers each test scripts.
///
/// It is the second implementation of the contract: the domain and
/// presentation suites pass with it as well as with the demo.
///
/// Each method takes the next scripted answer for it, in order. When none is
/// left, the `backend` it was given answers, such as the demo. With no
/// backend, it answers [defaultSignInTokenModel], [defaultRenewTokenModel],
/// or success for a revocation. An answer can be a value, a [Completer] the
/// test releases later, a throw, or, for a revocation, never.
final class ScriptedRemoteDataSource implements AuthRemoteDataSource {
  /// Creates a data source with no scripted answers.
  ///
  /// Parameters:
  /// * `backend` - Optional data source that answers every call with no
  ///   scripted answer; defaults to the fixed answers.
  ScriptedRemoteDataSource({this._backend});

  final AuthRemoteDataSource? _backend;

  /// User of the default sign-in token model.
  static const AuthUserModel defaultUser = AuthUserModel(
    userId: 'u-test-1',
    displayName: 'Test User',
    email: 'test@example.com',
  );

  /// Identity entity of [defaultUser].
  static const UserIdentity defaultIdentity = UserIdentity(
    userId: 'u-test-1',
    displayName: 'Test User',
    email: 'test@example.com',
  );

  /// Token model every unscripted sign-in answers with.
  static const AuthTokenModel defaultSignInTokenModel = AuthTokenModel(
    accessToken: 'scripted-at-1',
    accessTokenLifetimeSeconds: 900,
    refreshToken: 'scripted-rt-1',
    refreshTokenLifetimeSeconds: 3600,
    user: defaultUser,
  );

  /// Token model every unscripted renewal answers with.
  static const AuthTokenModel defaultRenewTokenModel = AuthTokenModel(
    accessToken: 'scripted-at-2',
    accessTokenLifetimeSeconds: 900,
    refreshToken: 'scripted-rt-2',
    refreshTokenLifetimeSeconds: 3600,
  );

  /// Sign-ins received, in order.
  final List<AuthCredentials> signInCalls = [];

  /// Refresh tokens that renewals received, in order.
  final List<String> renewCalls = [];

  /// Access and refresh tokens that revocations received, in order.
  final List<({String accessToken, String refreshToken})> revokeCalls = [];

  /// Optional callback that runs when a revocation arrives, before its
  /// answer, so a test can see what had already happened by then.
  void Function()? onRevoke;

  /// Token models the sign-ins and renewals answered with, in order.
  final List<AuthTokenModel> tokenAnswers = [];

  /// Scripted answers; each gets the answer the backend would give.
  final List<
    Future<Result<AuthTokenModel, AuthException>> Function(
      Future<Result<AuthTokenModel, AuthException>> Function() backend,
    )
  >
  _signInScript = [];
  final List<
    Future<Result<AuthTokenModel, AuthException>> Function(
      Future<Result<AuthTokenModel, AuthException>> Function() backend,
    )
  >
  _renewScript = [];
  final List<Future<Result<void, AuthException>> Function()> _revokeScript = [];

  /// Scripts the next sign-in to answer with [result].
  void answerSignIn(Result<AuthTokenModel, AuthException> result) =>
      _signInScript.add((_) async => result);

  /// Scripts the next sign-in to wait for the returned completer.
  Completer<Result<AuthTokenModel, AuthException>> answerSignInLater() {
    final completer = Completer<Result<AuthTokenModel, AuthException>>();
    _signInScript.add((_) => completer.future);
    return completer;
  }

  /// Scripts the next sign-in to give the backend's answer, held until the
  /// returned completer completes. The backend has answered by then.
  Completer<void> holdSignIn() {
    final hold = Completer<void>();
    _signInScript.add((backend) => _held(backend(), hold));
    return hold;
  }

  /// Scripts the next sign-in to throw [error].
  void throwOnSignIn(Object error) =>
      _signInScript.add((_) => Future.error(error));

  /// Scripts the next renewal to answer with [result].
  void answerRenew(Result<AuthTokenModel, AuthException> result) =>
      _renewScript.add((_) async => result);

  /// Scripts the next renewal to wait for the returned completer.
  Completer<Result<AuthTokenModel, AuthException>> answerRenewLater() {
    final completer = Completer<Result<AuthTokenModel, AuthException>>();
    _renewScript.add((_) => completer.future);
    return completer;
  }

  /// Scripts the next renewal to give the backend's answer, held until the
  /// returned completer completes. The backend has answered by then, so a
  /// session that ends meanwhile gets a late renewal.
  Completer<void> holdRenew() {
    final hold = Completer<void>();
    _renewScript.add((backend) => _held(backend(), hold));
    return hold;
  }

  /// Scripts the next renewal to throw [error].
  void throwOnRenew(Object error) =>
      _renewScript.add((_) => Future.error(error));

  /// Scripts the next revocation to answer with [result].
  void answerRevoke(Result<void, AuthException> result) =>
      _revokeScript.add(() async => result);

  /// Scripts the next revocation to never complete.
  void answerRevokeNever() =>
      _revokeScript.add(() => Completer<Result<void, AuthException>>().future);

  /// Scripts the next revocation to throw [error].
  void throwOnRevoke(Object error) =>
      _revokeScript.add(() => Future.error(error));

  @override
  Future<Result<AuthTokenModel, AuthException>> signIn({
    required String username,
    required String password,
  }) {
    signInCalls.add(AuthCredentials(username: username, password: password));
    Future<Result<AuthTokenModel, AuthException>> backend() =>
        _backend?.signIn(username: username, password: password) ??
        Future.value(const Ok(defaultSignInTokenModel));
    return _recorded(
      _signInScript.isNotEmpty ? _signInScript.removeAt(0)(backend) : backend(),
    );
  }

  @override
  Future<Result<AuthTokenModel, AuthException>> renew({
    required String refreshToken,
  }) {
    renewCalls.add(refreshToken);
    Future<Result<AuthTokenModel, AuthException>> backend() =>
        _backend?.renew(refreshToken: refreshToken) ??
        Future.value(const Ok(defaultRenewTokenModel));
    return _recorded(
      _renewScript.isNotEmpty ? _renewScript.removeAt(0)(backend) : backend(),
    );
  }

  @override
  Future<Result<void, AuthException>> revoke({
    required String accessToken,
    required String refreshToken,
  }) {
    revokeCalls.add((accessToken: accessToken, refreshToken: refreshToken));
    onRevoke?.call();
    if (_revokeScript.isNotEmpty) return _revokeScript.removeAt(0)();
    return _backend?.revoke(
          accessToken: accessToken,
          refreshToken: refreshToken,
        ) ??
        Future.value(const Ok(null));
  }

  Future<Result<AuthTokenModel, AuthException>> _recorded(
    Future<Result<AuthTokenModel, AuthException>> pending,
  ) async {
    final answer = await pending;
    if (answer case Ok(value: final tokenModel)) tokenAnswers.add(tokenModel);
    return answer;
  }

  static Future<Result<AuthTokenModel, AuthException>> _held(
    Future<Result<AuthTokenModel, AuthException>> pending,
    Completer<void> hold,
  ) async {
    final answer = await pending;
    await hold.future;
    return answer;
  }
}
