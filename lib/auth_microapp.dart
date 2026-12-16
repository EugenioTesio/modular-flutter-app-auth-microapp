/// @docImport 'src/data/data_sources/auth_remote_data_source.dart';
/// @docImport 'src/data/data_sources/auth_demo_remote_data_source.dart';
/// @docImport 'src/data/models/auth_token_model.dart';
/// @docImport 'src/data/models/auth_user_model.dart';
/// @docImport 'src/exceptions/auth_exception.dart';
///
/// The auth micro app: signs the user in and out, keeps the tokens, and
/// publishes the session of the modular Flutter app.
///
/// Hosts wire it into Core. Other micro apps never import it: they read the
/// session through Foundations' session context, and sign out through the
/// `/auth/v1/sign-out` endpoint.
///
/// This library exports:
/// * [AuthRemoteDataSource], the contract a backend implements, and the
///   models it returns, [AuthTokenModel] with its [AuthUserModel];
/// * [AuthDemoRemoteDataSource], which answers with demo accounts and no
///   network calls;
/// * [AuthException] and [AuthExceptionType], the outcomes a data source
///   returns.
library;

export 'src/data/data_sources/auth_demo_remote_data_source.dart';
export 'src/data/data_sources/auth_remote_data_source.dart';
export 'src/data/models/auth_token_model.dart';
export 'src/data/models/auth_user_model.dart';
export 'src/exceptions/auth_exception.dart';
