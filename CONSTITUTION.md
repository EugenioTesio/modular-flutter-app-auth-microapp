# Auth Micro App Constitution

The **local** constitution of the auth micro app, which signs users in and out, keeps the tokens, and publishes the session. It adds to the [global constitution](https://github.com/EugenioTesio/modular-flutter-app-container/blob/main/.specify/memory/constitution.md) (`.specify/memory/constitution.md` in the container repository), and never relaxes it.

**Extends**: global constitution 1.x

## Core Principles

### I. Own Authentication, Publish Only Identity

- Everything about authentication lives here: the sign-in screen, the backend calls, the tokens, their storage, and the rules that end a session.
- What leaves this package is limited to:
  - for hosts: the session stream, the sign-in path, the expiry check, and the API call interceptor;
  - for other micro apps: the `/auth/v1/sign-out` endpoint, which only ends a session.
- The session stream MUST carry identity only, and the user id is opaque and stable.
- The auth micro app MUST NOT navigate after a sign-in or a sign-out. It publishes a state, and Core's guard moves the user.

```mermaid
flowchart LR
    subgraph auth["Auth micro app"]
        keeper["AuthSessionKeeper<br/>tokens stay private"]
        store["Secure store"]
        keeper <--> store
    end
    keeper -->|"sessionChanges<br/>identity only"| host["Host"]
    keeper -->|"apiCallInterceptor<br/>token on the call only"| host
    host -->|"checkSessionExpiry()"| keeper
    apps["Other micro apps"] -->|"/auth/v1/sign-out"| keeper
```

### II. One Session, One Keeper

- `AuthSessionKeeper` is the only holder of the current session. The published state lives in a `switchable_state` store. The tokens and the epoch MUST stay in private fields, because a host's state observers can read every store.
- The first state a listener receives is the restored session. Restoring reads only the secure store, never the network, and finishes within 1 second.
- A listener that comes later first receives the current state. The stream MUST survive a dispose and a second `initialize`, which Core's startup retry needs.

```mermaid
stateDiagram-v2
    [*] --> Restoring: initialize
    Restoring --> SignedIn: valid stored session
    Restoring --> SignedOut: none, expired, or unreadable
    SignedOut --> SignedIn: sign-in accepted
    SignedIn --> SignedIn: renewal, or another user signs in
    SignedIn --> SignedOut: sign-out
    SignedIn --> SignedOut: refresh token expired
    SignedIn --> SignedOut: renewal rejected
```

### III. One Renewal at a Time, Bound to Its Session

- Calls that need a new token MUST share one renewal.
- A renewal belongs to the session that started it. If that session has ended when the answer arrives, the answer MUST be discarded, its tokens revoked, and the waiting calls stopped with `unauthorized`.
- Only an expired refresh token, a rejected renewal, or a sign-out ends a session. An unreachable backend, a backend error, and time in the background do not.
- A call is retried at most once.

```mermaid
flowchart TD
    call["onRequest"] --> signed{"Signed in?"}
    signed -->|"no"| plain["Send without a token"]
    signed -->|"yes"| fresh{"Access token valid<br/>for more than 30 s?"}
    fresh -->|"yes"| attach["Add the token and send"]
    fresh -->|"no"| refresh{"Refresh token<br/>expired?"}
    refresh -->|"yes"| finish["End the session,<br/>stop with unauthorized"]
    refresh -->|"no"| renew["Renew, shared<br/>by every waiting call"]
    renew -->|"accepted"| attach
    renew -->|"rejected"| finish
    renew -->|"unreachable or error"| stop["Stop with that exception,<br/>keep the session"]
    renew -->|"session ended meanwhile"| late["Discard and revoke,<br/>stop with unauthorized"]
    attach --> error{"onError:<br/>401, first try?"}
    error -->|"yes"| again["Renew if still needed,<br/>then ask for one retry"]
    error -->|"no"| pass["Pass the exception on"]
```

### IV. The Device Comes First on Sign-Out

- Signing out MUST end the session on the device before it contacts the backend: the stored session is deleted and signed out is published, and then the tokens are revoked.
- A revocation that doesn't succeed is logged as a warning, and MUST NOT bring the session back.
- Concurrent sign-outs publish once and revoke once. Signing out while signed out succeeds and changes nothing.

### V. Secrets Never Leave

- No password, token, or username may appear in a log, an analytics event, a crash report, a session state, a message, an inter-module answer, or a `toString`.
- The password lives only in the sign-in screen's memory, until it is sent, and is never stored.
- A warning names its cause by type, never by value. Analytics say what happened (signed in, sign-in refused, session ended) and its type or reason only.
- Every new output MUST be added to the privacy suite in `test/privacy/`.

### VI. Time Is Injected, Lifetimes Come From the Answer

- Code MUST read the time from the injected `DateTime Function() now`.
- An expiry is computed from the lifetime in the answer, when it arrives, and never from the token's content.
- A renewal without a new refresh token keeps the current one and its expiry.

### VII. The Backend Is Replaceable, the Demo Is Temporary

- `AuthRemoteDataSource` is the only way to the backend. Each call returns a result and MUST NOT throw.
- Replacing the data source MUST change no file in `domain/` or `presentation/`. Suites that reach a data source run once per variant.
- The demo data source MUST be refused in production, before the first screen. Until a real one exists, every production start stops, by design.
- The demo stands in for the backend only. Storage is always real.

**Checked by**: `test/architecture/layer_rules_test.dart` and `test/support/data_source_variants.dart`.

## Local Constraints

- The id is `auth`, routes start with `/auth`, and the sign-in route is `/auth/sign-in`, with `requiresAuthentication: false`.
- `AuthMicroApp()` takes no state adapter and no data source. `initialize` reads the adapter from `Injector.I`, and registers its own data source there under `auth`.
- The interceptor implements Foundations' `ApiCallInterceptor`, isn't exported, and is listed by hosts last, as it is.
- The example wires Core by hand, because `core_kit` depends on this package.
- Public names start with `Auth`.

## Quality Gates

The global gates run in the package and in `example/`. These are added:

| Gate | Passes when |
|------|-------------|
| Layers | `test/architecture/` passes |
| Privacy | `test/privacy/` finds no secret in any recorded output |
| Accessibility | The sign-in screen passes the guideline checks, and nothing is cut off at 200% text size |
| State libraries | The keeper and publisher suites pass on Riverpod and on Cubit |

## Governance

The global constitution's rules on precedence, amendments, versioning, and compliance apply. A change to this file goes through a pull request in this repository. `CLAUDE.md` and `.github/pull_request_template.md` explain how to follow these rules day to day.

**Version**: 1.0.0 | **Ratified**: 2026-12-22 | **Last Amended**: 2026-12-22
