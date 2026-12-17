import 'package:foundations/foundations.dart';

/// Provider of the `/auth/v1/sign-out` endpoint, through which any other
/// micro app signs the user out.
///
/// It takes no parameters, and answers success with no data once the session
/// has ended on the device, or at once when nobody is signed in. It never
/// waits for the tokens to be revoked, and never answers an error.
final class AuthSignOutEndpointProvider implements DataEndpointProvider {
  /// Creates the provider.
  ///
  /// Parameters:
  /// * `signOut` - Signs the user out; completes once the signed-out state
  ///   is published.
  const AuthSignOutEndpointProvider(this._signOut);

  final Future<void> Function() _signOut;

  @override
  InterModuleEndpoint get endpoint =>
      const InterModuleEndpoint(url: '/auth/v1/sign-out');

  @override
  Future<InterModuleCommunicationResponse<Map<String, Object?>>> handle(
    Map<String, Object?> parameters,
  ) async {
    await _signOut();
    return const InterModuleCommunicationResponse.success({});
  }
}
