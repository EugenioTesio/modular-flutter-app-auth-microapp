## What changes

<!-- One or two sentences on what this pull request changes and why. -->

## Version impact

Pick one. Below 1.0.0, a breaking change bumps the minor version; from 1.0.0
on, it bumps the major version.

- [ ] **Compatible**: no public element was removed, renamed, or changed in a
  way that breaks existing hosts or data sources.
- [ ] **Breaking**: a public element was removed, renamed, or changed in a way
  that needs host or data source changes. This includes adopting a breaking
  Foundations release.

## Migration notes

<!-- Required for a breaking change: what each host or data source must
change, with before and after code. Write "None" otherwise. -->

## Checklist

**Documentation**

- [ ] Every new or changed public element has a dartdoc comment in the house
  style: role summary, "Use this…", "This is **not**…", "Built-in:…",
  parameters, outcomes and failures, and a usage example.
- [ ] `flutter analyze` and `dart doc --dry-run` report 0 issues, in the
  package and in `example/`.

**Inclusion rules**

- [ ] Runtime dependencies are still only `flutter` and `foundations`, and no
  file under `lib/` imports Core, `core_kit`, or another micro app.
- [ ] The layers hold: the domain imports only itself, `exceptions/`, and
  Foundations; the presentation layer imports nothing under `data/`.
- [ ] No Foundations capability is implemented here. The micro app implements
  only `MicroApp`, the endpoint providers it offers, and its own contracts.
- [ ] No password, token, or username reaches a log, analytics event, crash
  report, session state, message, or `toString`.

**Deprecation**

- [ ] A public element that will be removed is marked `@Deprecated` for at
  least one minor release first, with the replacement named in the message.

**Changelog**

- [ ] `CHANGELOG.md` has an entry under the next version, with the Added,
  Changed, Deprecated, Removed, and Breaking sections.
- [ ] The entry states the Foundations version it builds on.

**Tests**

- [ ] New behavior has tests in Gherkin notation, and the privacy suite covers
  every new output.
