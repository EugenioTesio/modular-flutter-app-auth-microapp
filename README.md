# Auth micro app

The auth micro app signs the user in and out of the modular Flutter app, keeps
the tokens, and publishes the session. Its only runtime dependencies are
Flutter and Foundations **0.7.0**. Its host runs Core **0.4.0** or later,
which gives it the host's state adapter.

It is built for the
[modular Flutter app container](https://github.com/EugenioTesio/modular-flutter-app-container),
where it lives as the `auth-microapp` submodule. Releases are git tags
`vX.Y.Z`.

## What it owns

- **The sign-in screen**, at `/auth/sign-in`. Core's guard opens it whenever a
  signed-out user asks for a screen that needs sign-in, and returns the user
  there afterwards.
- **The session.** It keeps the tokens in the secure store, restores them at
  startup with no network call, and publishes the session as a
  `Stream<SessionState>`. Other micro apps read it through their context's
  `session` and never see a token.
- **The tokens on backend calls.** Its API call interceptor gives every call
  of every other micro app the access token, renews the token first when it
  expires within 30 seconds, and after a `401` renews it and asks Core for one
  retry. One renewal runs at a time.
- **The end of the session.** It ends when the refresh token has expired, when
  the backend refuses a renewal, and when any micro app requests the data
  endpoint `/auth/v1/sign-out`. The session ends on the device first; the
  tokens are revoked afterwards, without waiting.
- **Its backend.** The auth micro app brings its own data source: the host
  never passes one. For now that is the demo data source below.

Other micro apps never import this package. No password, token, or username
reaches a log, an analytics event, a crash report, or a session state.

## Wiring it into a host

The simplest way is `core_kit`'s `.withAuth()`, which does all of this in one
call. `core_kit` lives in the Core repository, under `packages/core_kit`.

By hand, as this package's example does, a host:

1. creates one `AuthMicroApp`. It takes no state adapter: in `initialize` it
   reads the one the host gives Core from `Injector.I`, where Core registers
   it, and makes its session state store with it;
2. lists it **first** among the micro apps, so the session is restored before
   the others start;
3. passes its `sessionChanges` and `signInPath` to Core;
4. lists its `apiCallInterceptor` **last** among the API interceptors, as it
   is: it is Foundations' `ApiCallInterceptor`, which Core runs directly;
5. calls its `checkSessionExpiry` each time the app returns to the
   foreground, from an app wrapper that holds an `AppLifecycleListener`.

```dart
final auth = AuthMicroApp();

await CoreBootstrap.run(
  runApp,
  configuration: CoreConfiguration(
    // …
    stateAdapter: const RiverpodStateAdapter(),
    microApps: [auth, ...otherMicroApps],
    sessionChanges: auth.sessionChanges,
    signInPath: auth.signInPath,
    appWrappers: [ExampleAuthLifecycleWatcher.wrapperFor(auth), ...appWrappers],
    apiInterceptors: [...apiInterceptors, auth.apiCallInterceptor],
  ),
);
```

`ExampleAuthLifecycleWatcher` is the example's own wrapper, in `example/lib/`.
A host writes its own, or gets one from `core_kit`.

Leaving a step out has a cost:

- A host that never runs `checkSessionExpiry` gets no check on returning to
  the foreground. An expired session then ends only at the next backend call.
- A host that leaves out the interceptor sends every call without a token.

## The demo data source

`AuthDemoRemoteDataSource` answers like a backend, with no network call. The
auth micro app's tokens from it last 60 seconds (access) and 5 minutes
(refresh), so a renewal shows within a minute and an unused session ends after
5 minutes. The auth micro app refuses to start with it in the production
environment, with an `AuthDemoDataSourceInProductionException`.

| Username | Password | Signs in as |
|----------|----------|-------------|
| `ada` | `demo-pass-1` | Ada Demo, `ada@example.com` |
| `grace` | `demo-pass-2` | Grace Demo, `grace@example.com` |

These usernames reproduce the other outcomes, with any non-empty password:

| Username | Outcome | The screen says |
|----------|---------|-----------------|
| `demo.locked` | `accountLocked` | the account is locked; contact support |
| `demo.offline` | `unreachable` | it can't reach the server |
| `demo.error` | `backendError` | something went wrong |
| any other combination | `invalidCredentials` | the username or password is incorrect |

## Running the example

The example starts the full Core with the auth micro app and a sample micro
app whose screen needs sign-in. It needs no backend, account, key, or
configuration file.

```bash
cd example && flutter run
```

Sign in as `ada` / `demo-pass-1`. The sample screen shows the identity, sends
a test call through Core (it ends `noConnectivity`: the example's address
never resolves), and signs out through the sign-out endpoint.

To see the production refusal, which stops startup on the "startup failed"
screen:

```bash
cd example && flutter run --dart-define=AUTH_EXAMPLE_ENVIRONMENT=production
```

## A real backend, later

A later release adds a data source for a real backend. It implements
`AuthRemoteDataSource` and sends its calls through the auth micro app's
`ApiClient`, so they reach the environment's base address. Its own calls pass
the interceptor unchanged. A typical mapping of its outcomes:

| The backend answers | The data source returns |
|---------------------|-------------------------|
| an OAuth 2.0 token response | `Ok(AuthTokenModel.fromJson(body))` |
| `noConnectivity` or `timeout` | `unreachable` |
| `invalid_grant` | `invalidCredentials` on sign-in, `tokenRejected` on renewal |
| a lockout | `accountLocked` |
| anything else | `backendError`, with the `ApiException` kept |

Lifetimes are whole seconds, and the auth micro app computes each expiry when
the answer arrives. The domain and presentation suites already run over two
data sources, so a new one changes neither layer.

## Development

```bash
flutter analyze && dart doc --dry-run && flutter test
```

Core is a development dependency: tests that need a host start the real Core.
`CLAUDE.md` lists the conventions, and the container's
`specs/004-auth-microapp/` holds the specification.
