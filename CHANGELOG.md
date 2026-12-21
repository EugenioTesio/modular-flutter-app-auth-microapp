# Changelog

All notable changes to the auth micro app. The package follows
[semantic versioning](https://semver.org): below 1.0.0, a breaking change
bumps the minor version. Releases are git tags `vX.Y.Z`.

Each entry has the same sections, even when one is empty, and states the
Foundations version it builds on.

## 0.1.1

**Builds on** Foundations **0.7.1**, pinned by the git tag `v0.7.1` of
[`modular-flutter-app-foundations`](https://github.com/EugenioTesio/modular-flutter-app-foundations).
Its host runs Core **0.4.1** or later, which pins the same Foundations. Tests
start Core **0.4.1**, a development dependency only. Compatible with 0.1.0.

### Added

None.

### Changed

- The "Sign in" button stays above the on-screen keyboard while a field has
  focus, through `design_system` 0.4.1. The keyboard used to hide it.

### Deprecated

None.

### Removed

None.

### Breaking

None.

## 0.1.0

The first release. **Builds on** Foundations **0.7.0**, pinned by the git tag
`v0.7.0` of
[`modular-flutter-app-foundations`](https://github.com/EugenioTesio/modular-flutter-app-foundations).
Its host runs Core **0.4.0** or later, which registers the host's state
adapter in `Injector.I`. Tests start Core **0.4.0**, a development dependency
only.

### Added

- `AuthMicroApp`, the micro app a host lists first. It has the sign-in route
  `/auth/sign-in`, the session stream `sessionChanges`, `checkSessionExpiry`
  for each return to the foreground, and the data endpoint
  `/auth/v1/sign-out`, which any micro app requests to sign the user out.
  It takes no state adapter: it makes its session state store with the one
  Core registers in `Injector.I`.
- `AuthMicroApp.apiCallInterceptor`, Foundations' `ApiCallInterceptor`, which
  a host lists last. It gives calls the access token, renews it one call at a
  time, and after a `401` renews it and asks for one retry.
- The sign-in screen: field messages, progress, a message per outcome
  announced to screen readers, the password's show and hide control, and
  autofill hints.
- The session in the secure store, restored at startup with no network call.
  A stored value that can't be used is deleted, with a warning that names
  only the cause.
- `AuthRemoteDataSource`, the contract of the backend, with the models
  `AuthTokenModel` and `AuthUserModel`, and `AuthException` with
  `AuthExceptionType`.
- `AuthDemoRemoteDataSource`, with two demo accounts and usernames that
  reproduce each outcome. The auth micro app registers it, and refuses it in
  production with `AuthDemoDataSourceInProductionException`.
- An example app on the full Core.

### Changed

None.

### Deprecated

None.

### Removed

None.

### Breaking

None.
