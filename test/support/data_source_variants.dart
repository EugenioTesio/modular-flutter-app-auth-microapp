import 'package:auth_microapp/auth_microapp.dart';
import 'package:auth_microapp/src/domain/entities/auth_credentials.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

import 'scripted_remote_data_source.dart';

/// Data source that answers a suite: the demo, or the scripted one's own
/// defaults.
///
/// Both are reached through a [ScriptedRemoteDataSource], which records the
/// calls. An answer a test scripts replaces the backend's in both variants.
enum AuthDataSourceVariant {
  /// The demo data source, with no delay.
  demo(
    validCredentials: AuthCredentials(username: 'ada', password: 'demo-pass-1'),
    identity: UserIdentity(
      userId: 'u-1f6c0a2e',
      displayName: 'Ada Demo',
      email: 'ada@example.com',
    ),
  ),

  /// The scripted data source alone.
  scripted(
    validCredentials: AuthCredentials(username: 'tester', password: 'secret'),
    identity: ScriptedRemoteDataSource.defaultIdentity,
  );

  const AuthDataSourceVariant({
    required this.validCredentials,
    required this.identity,
  });

  /// Credentials a sign-in succeeds with.
  final AuthCredentials validCredentials;

  /// Identity that signing in with [validCredentials] gives.
  final UserIdentity identity;

  /// Returns a new data source.
  ///
  /// Parameters:
  /// * [now] - Clock the demo reads; defaults to [DateTime.now].
  ScriptedRemoteDataSource create({DateTime Function() now = DateTime.now}) =>
      ScriptedRemoteDataSource(
        backend: switch (this) {
          demo => AuthDemoRemoteDataSource(delay: Duration.zero, now: now),
          scripted => null,
        },
      );

  /// Returns credentials whose next sign-in on [source] answers [type].
  ///
  /// The demo reproduces every type it can by username. The others are
  /// scripted.
  ///
  /// Parameters:
  /// * [source] - The data source [create] returned.
  /// * [type] - The type to answer with.
  AuthCredentials credentialsAnswering(
    ScriptedRemoteDataSource source,
    AuthExceptionType type,
  ) {
    final demoUsername = switch (type) {
      _ when this == scripted => null,
      AuthExceptionType.invalidCredentials => 'ada',
      AuthExceptionType.accountLocked => 'demo.locked',
      AuthExceptionType.unreachable => 'demo.offline',
      AuthExceptionType.backendError => 'demo.error',
      AuthExceptionType.tokenRejected => null,
    };
    if (demoUsername != null) {
      return AuthCredentials(username: demoUsername, password: 'wrong-pass');
    }
    source.answerSignIn(Err(AuthException(type: type)));
    return validCredentials;
  }
}

/// Runs a suite once per [AuthDataSourceVariant], which proves the domain
/// and the presentation don't depend on which data source answers.
abstract final class AuthDataSourceVariants {
  /// Declares [body] in one group per variant.
  ///
  /// Parameters:
  /// * [body] - Declares the suite for the variant it gets.
  static void forEach(void Function(AuthDataSourceVariant variant) body) {
    for (final variant in AuthDataSourceVariant.values) {
      group('Given the ${variant.name} data source', () => body(variant));
    }
  }
}
