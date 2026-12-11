# Contributing

## Setup

The Xcode project, its XcodeGen spec and the setup steps arrive with the skeleton (#5). The project is generated from `project.yml`, so a setting that lives only in the `.xcodeproj` is lost on the next generate.

## Checks

The format check is Apple's swift-format, which ships inside Xcode 16 and later, so it needs no install. Its configuration is `.swift-format` at the root.

```bash
swift format --in-place --recursive .   # fix formatting
swift format lint --strict --recursive . # the check: fails on any unformatted file
```

The check runs in two places, and neither is an Xcode build phase:

- **Pre-commit hook**: `.githooks/pre-commit` lints the staged Swift files. The repo sets `git config core.hooksPath .githooks`.
- **CI**: on every PR into `dev`, GitHub Actions runs the format check, the build and the tests on a macOS runner. A PR merges on green.

The hook, the config and the CI workflow land with #5. Until then this section describes the target.

## Tests

- **Test through the public seams.** Assert on what a module returns or what a view is given to draw, not on its internals. The one boundary to fake is the network: the server the app reads from. Don't fake the app's own types.
- **Decoding is tested against snapshot documents, never hand-built JSON.** Use two sources: the live copies on `prototype/first-release` and Lookout's goldens (`tests/golden/` in Lookout).
- **Goldens are checked-in copies.** Tests read only the copies in this repo; they never read `../lookout` or the network. A script refreshes the copies from `../lookout`, and each refresh is its own commit that names the Lookout commit it copied. ADR-0001 is why: the repos share nothing at build time.
- Name a test for the behaviour it pins. Cover the error paths: a missing field, an unreadable `schema_version`, a server that fails.
- Build test-first where the behaviour is clear (the `tdd` skill).

## Branches

- Branch `feat/*`, `fix/*`, `docs/*` or `chore/*` off `dev`, and open the PR into `dev`. A release is a PR from `dev` into `main`.
- Commit and PR titles follow Conventional Commits (`feat(now): ...`, `docs: ...`). The body says why.

## Standards

Every rule here is a review finding when broken. A rule that needs an exception names the reason here, beside the rule.

### The app decides nothing

The app is a second reader of the snapshot (ADR-0002). Lookout's Python decides; Swift draws what it decided.

- Swift computes no threshold, usual band, finding sentence, feature choice, gap status, widget view or tile title. Each one arrives in the snapshot.
- A value the app needs and the snapshot lacks becomes a Lookout issue on `stonematt/lookout`. The Swift change waits for the Lookout release.
- Formatting a value for display (units, number style, relative time) is the app's job. Choosing which value to show is not.
- A missing value stays visible as missing. It is never drawn as zero or as the last value seen.

### Stations

- Stations come from the station index of the current server (ADR-0004). No station MAC appears in Swift source, including as a default or a preview value. Previews and tests take their stations from snapshot copies.

### Decoding

- Decoding follows the snapshot contract (`lookout/snapshot/model.py`, Lookout ADR-0008). Unknown fields are ignored, so an additive Lookout change never breaks the app.
- A `schema_version` the app cannot read shows a clear state on screen. It never crashes and never draws a partial snapshot as whole.

### Module shape

Few, deep modules, in the `codebase-design` vocabulary:

- One module reads a server. It is the only code that makes a network request.
- One module decodes the snapshot into the app's types.
- Views only draw. A view takes decoded values and reads no server and no raw JSON.
- A new dependency (a Swift package) needs a reason in its PR, and the PR names what it replaces.

### Names

- Names in code follow `GLOSSARY.md` and Lookout's glossary (`../lookout/GLOSSARY.md`) exactly: `station`, `snapshot`, `stationIndex`, `widgetView`. A term neither glossary has goes into the right glossary first.

### Design

- Colours, type and spacing come from Lookout's design system tokens (`tokens.json` in Lookout), not from the site's CSS or from literals in a view (ADR-0003).

### iOS conventions

- When an Apple convention drives a choice that a reader new to Xcode would not guess (an entitlement, an `Info.plist` key, a widget timeline rule), a one-line comment or a doc says why.

### Secrets

- The APNs key, the App Store Connect API key and any signing material never enter the repo, including in tests or scripts.
