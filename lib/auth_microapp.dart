/// @docImport 'src/auth_micro_app.dart';
/// @docImport 'src/data/data_sources/auth_remote_data_source.dart';
/// @docImport 'src/data/data_sources/auth_demo_remote_data_source.dart';
/// @docImport 'src/data/models/auth_token_model.dart';
/// @docImport 'src/data/models/auth_user_model.dart';
/// @docImport 'src/exceptions/auth_demo_data_source_in_production_exception.dart';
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
/// * [AuthMicroApp], the micro app a host lists first and connects to Core,
///   with its [AuthMicroApp.apiCallInterceptor], Foundations'
///   `ApiCallInterceptor` that a host lists last so calls carry the access
///   token;
/// * [AuthRemoteDataSource], the contract of the auth micro app's backend,
///   which it registers in `Injector.I` and tests replace there, and the
///   models it returns, [AuthTokenModel] with its [AuthUserModel];
/// * [AuthDemoRemoteDataSource], which answers with demo accounts and no
///   network calls, and is for now the auth micro app's only data source;
/// * [AuthException] and [AuthExceptionType], the outcomes a data source
///   returns;
/// * [AuthDemoDataSourceInProductionException], which stops a production
///   startup that uses the demo data source.
library;

export 'src/auth_micro_app.dart';
export 'src/data/data_sources/auth_demo_remote_data_source.dart';
export 'src/data/data_sources/auth_remote_data_source.dart';
export 'src/data/models/auth_token_model.dart';
export 'src/data/models/auth_user_model.dart';
export 'src/exceptions/auth_demo_data_source_in_production_exception.dart';
export 'src/exceptions/auth_exception.dart';
