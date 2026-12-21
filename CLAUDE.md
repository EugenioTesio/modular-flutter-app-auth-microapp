# Auth micro app

The micro app that signs the user in and out, keeps the tokens, and publishes the session of the modular Flutter app. Hosts wire it into Core. Other micro apps never import it: they read the session through Foundations' `SessionContext`, and sign out through the `/auth/v1/sign-out` endpoint.

## Public API documentation (required)

Every exported declaration has a proper dartdoc comment, updated in the same change as the code. Follow the shape in the container repository's `CLAUDE.md` ("Public API documentation"):

- **Types**: a role-noun summary ("Contract that…", "Value that…", "Exception returned when…"), then "Use this when…", "This is **not**…", "Built-in: …", any rules, and a "Usage from a host:" label directly above a ` ```dart ` block.
- **Constructors**: "Creates a/an <thing>.", then `Parameters:` with `* [name] - Description` lines.
- **Methods**: a third-person verb summary, `Parameters:`, then what they return and how they fail.
- **Fields**: a noun phrase. Nullable fields start with "Optional…", booleans with "Whether…".
- Use `[links]`, with `/// @docImport` where needed. No `@param` tags and no spec IDs. `public_member_api_docs`, `comment_references`, and `dart doc --dry-run` must stay at 0 issues.

## Other conventions

- Runtime dependencies are only `flutter` and `foundations` (`test/architecture/dependency_rules_test.dart`). Core is a development dependency: tests that need a host start the real Core, and no file under `lib/` imports it.
- Clean architecture in three layers under `lib/src/`: `domain/` imports only itself, `exceptions/`, and Foundations, except `domain/mappers/`, which also imports `data/models/`; `presentation/` never imports `data/` (`test/architecture/layer_rules_test.dart`). `lib/src/auth_micro_app.dart` is the composition root.
- Data layer names: the backend contract is `AuthRemoteDataSource` (demo: `AuthDemoRemoteDataSource`), and every data-layer model ends in `Model` and lives in `lib/src/data/models/` (`AuthTokenModel`, `AuthUserModel`, `AuthStoredSessionModel`).
- Entities are the bridge between models and the presentation layer. Models are plain classes with `fromJson` and `toJson` only. Mappers in `lib/src/domain/mappers/` (`AuthUserMapper`, `AuthStoredSessionMapper`) hold static `toEntity` and `fromEntity`, and the repository calls them, so no model reaches `presentation/`. Only entities (`AuthCredentials`, `AuthTokens`, `AuthSession`) extend `Equatable`, which Foundations re-exports (never add `equatable` to `pubspec.yaml`), and every entity has `copyWith`. Session events (`domain/events/`) and exceptions write `==` and `hashCode` by hand. Every type that holds a token, a password, or personal data overrides `toString`.
- The API call interceptor is Foundations' `ApiCallInterceptor`, implemented internally by `AuthApiCallInterceptor` (`presentation/api/`, not exported). Hosts list `AuthMicroApp.apiCallInterceptor` last in `CoreConfiguration.apiInterceptors`, as it is. `onRequest` sets the token, renewing it first when needed; `onError` renews it after a `401` and asks for one retry.
- `AuthMicroApp` takes no state adapter. Core (0.4.0 and later) registers the host's `StateAdapter` unnamed in `Injector.I`, and `initialize` reads it there and gives it to `AuthSessionKeeper.createSessionState`. The keeper exists from construction, because hosts read `sessionChanges` and `apiCallInterceptor` before Core starts, so everything that reads `keeper.sessionState` waits for `keeper.restored` first. Tests that build a keeper call `AuthSessionKeeper()..createSessionState(adapter)`.
- Privacy: no password, token, or username in a log, analytics event, crash report, session state, message, or `toString` (`test/privacy/`).
- Error types are named `…Exception` and live in `lib/src/exceptions/`, one file each. Use "type", not "kind", and "exception", never "failure". Scope names to their feature (`Auth…`). Group helpers as static methods, and prefer SDK helpers.
- Time comes from an injected `DateTime Function() now`.
- UI uses Design System components and widget classes, never methods that return widgets.
- Tests are written in Gherkin notation (`// Feature:`, `group('Given …')`, `test('When …, Then …')`). Tests that need a host start the real Core through `test/support/auth_test_host.dart`, with in-memory stores registered through `CoreConfiguration.overrides`.
- A suite under `test/domain/` or `test/presentation/` that reaches a data source runs once per data source, through `AuthDataSourceVariants.forEach` (`test/support/data_source_variants.dart`). Read tokens from `source.tokenAnswers` instead of hard-coding them, and use `holdSignIn` or `holdRenew` to delay an answer.

The container repository's `CLAUDE.md` and `specs/004-auth-microapp/` hold the full conventions and the spec.
