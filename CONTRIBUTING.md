# Contributing

## Setup

You need Xcode (16 or later; CI pins the newest Xcode on its runner) and XcodeGen (`brew install xcodegen`). The project is generated from `project.yml`; `Lookout.xcodeproj` is not committed, so a setting that lives only in the `.xcodeproj` is lost on the next generate.

```bash
git config core.hooksPath .githooks   # once per clone: the pre-commit format check
xcodegen generate                     # after a pull, and after any change to project.yml
open Lookout.xcodeproj
```

The app targets iOS 18 on iPhone. Its bundle id (`APP_BUNDLE_ID`) and Home Screen name (`INFOPLIST_KEY_CFBundleDisplayName`) are each set once, in `project.yml`.

### Layout

- `Lookout/Server/`: the only network code. `Transport` is the seam; `LookoutServer` builds the paths.
- `Lookout/Snapshot/`: `SnapshotDecoder` and the decoded types. The only code that reads raw JSON.
- `Lookout/App/`: the app entry, `AppModel` (the app's state), and the stores it keeps between launches: `ServerListStore` (the server list and the open server), `StationChoiceStore` (the last station per server) and `SnapshotStore` (the last station index and snapshots per server, saved as sent and read back through `SnapshotDecoder`). `ServerAddress` turns a typed address into a server's base URL (HTTPS only).
- `Lookout/Views/`: views that draw decoded values. `Lookout/Display/Format.swift` formats them; `Lookout/Display/StationTime.swift` turns snapshot timestamps into dates and station-local times, and holds the one rule for a time zone the device does not know (the time shows as missing); `Lookout/Display/DataAge.swift` words the age of the newest reading and holds the stale limit. `Lookout/Display/Spoken.swift` words the same values for VoiceOver.
- `Lookout/Design/`: `Tokens` (from `Resources/tokens.json`) and `Lexend`.
- `Lookout/Resources/PrivacyInfo.xcprivacy`: the privacy manifest. `BundleDeclarationsTests` checks it in the built app, with the encryption declaration and the Lexend license.
- `LookoutTests/Fixtures/`: the checked-in copies of Lookout's documents (below).
- `LookoutUITests/`: Xcode's accessibility audit over the Overview (stale, offline and could not refresh), the temperature zoom and Settings, launched on the live snapshot copies. It runs with the unit tests, in CI too.

### Snapshot copies

`scripts/refresh-snapshot-copies.sh [path-to-lookout]` copies Lookout's goldens (`tests/golden/snapshots`, `stations`, `status`) and `design-system/tokens.json` from a Lookout checkout (default `../lookout`), and the live copies from `origin/prototype/first-release:prototype/first-release/data/`. It prints the two commits it copied from. Commit the result on its own, naming both commits.

### Run against snapshot copies (DEBUG)

A DEBUG build takes a launch argument that reads snapshot copies from a directory on the Mac instead of the network. The simulator can read the Mac's files, so no copy goes into the app:

```bash
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutFixtures "$PWD/LookoutTests/Fixtures/live"
```

The directory needs a `stations.json` station index and a dashboard document for its first station. In Xcode, add the same argument under Product > Scheme > Edit Scheme > Run > Arguments, and do not commit the scheme.

`-LookoutTemperatureZoom YES` (DEBUG) pushes the temperature zoom as soon as the now tile draws, so the simulator reaches it without a tap. Add it after the fixtures argument:

```bash
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutFixtures "$PWD/LookoutTests/Fixtures/live" -LookoutTemperatureZoom YES
```

Two more DEBUG arguments reach the nav bar's screens without a tap:

- `-LookoutSettings YES` opens Settings (the server list) at launch.
- `-LookoutStationMenu YES` opens the station menu at launch. SwiftUI cannot open a `Menu` in code, so this DEBUG-only hook (`Lookout/Views/StationMenuAtLaunch.swift`) asks UIKit through a private selector; it never ships. The simulator takes a few seconds to draw the first menu: take the screenshot 10 seconds after launch. The Server submenu inside it still needs a tap.

```bash
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutFixtures "$PWD/LookoutTests/Fixtures/live" -LookoutSettings YES
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutFixtures "$PWD/LookoutTests/Fixtures/live" -LookoutStationMenu YES
```

With `-LookoutFixtures`, every server address answers with the same snapshot copies, so adding any `https://` address in Settings adds it; with `-LookoutOffline`, every address is unreachable; with `-LookoutServerError`, every address answers with a 500.

### See the stale, offline and could-not-refresh states (DEBUG)

The app saves the last snapshot it read for each station on each server, in its Caches directory, and shows it at once on the next launch.

- **Stale**: the snapshot copies are days old, so `-LookoutFixtures` (above) already shows the stale live line ("Stale: 1 d 12 h old"). The stale limit is the web's 15 minutes, kept in one place, `DataAge.staleAfterMs` in `Lookout/Display/DataAge.swift`, until stonematt/lookout#802 publishes it.
- **Offline**: `-LookoutOffline` makes every server read fail as unreachable. Launch once without it (live or with `-LookoutFixtures`) so a snapshot is saved, then relaunch with it:

```bash
xcrun simctl terminate <UDID> com.stonecover.lookout
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutOffline
```

The Overview shows the saved snapshot and "Offline. Showing the last saved snapshot." With nothing saved (a fresh install), it shows "Could not reach the server".

- **Could not refresh**: `-LookoutServerError` makes every server read answer with a 500. As for offline, launch once without it so a snapshot is saved, then relaunch with it:

```bash
xcrun simctl terminate <UDID> com.stonecover.lookout
xcrun simctl launch <UDID> com.stonecover.lookout -LookoutServerError
```

The Overview keeps the saved snapshot, with its age on the live line, and shows "Could not refresh" under it. With nothing saved, it shows "Could not read the snapshot". An unreadable body does the same; an unsupported `schema_version` over a saved snapshot shows "The server sends snapshot version N, which this app cannot read." (`AppModelTests` covers it; no launch argument reaches it).

### The server list and the App Group (second release)

The server list is kept by `ServerListStore` alone (`Lookout/App/ServerListStore.swift`), in the app's standard defaults. Widgets in the second release must read it, so it moves into an App Group container then. That release changes:

1. **The App Group id**: `group.` plus the confirmed bundle id.
2. **The entitlement**: `com.apple.security.application-groups` with that id, on the app and the widget targets in `project.yml`.
3. **Matt's team**: both targets signed with a team that can register the App Group. The team ID stays out of the repo, as below.
4. `ServerListStore.init` passes `UserDefaults(suiteName: <group id>)` and copies the standard defaults' list over once.

The first release builds unsigned for the simulator (`CODE_SIGNING_ALLOWED=NO`), so no entitlement is embedded: `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` returns nil there, and a `UserDefaults` suite named for a group lands in the app's own container, where a widget could not read it.

### Run on your iPhone with a personal team

A free personal Apple team can install a local build on your own phone. It expires after 7 days; reinstall to renew. Nothing here is committed: the team ID stays in your local project.

1. Xcode > Settings > Accounts: sign in with your Apple Account. It adds a "Personal Team".
2. In `project.yml`, change `APP_BUNDLE_ID` to a temporary one (for example add your initials). Do this even if Xcode accepts the real one, which is kept for the LLC's team, and do not commit the change. Then run `xcodegen generate`, open `Lookout.xcodeproj`, select the Lookout target > Signing & Capabilities, and pick your Personal Team.
3. Connect the iPhone by cable, unlock it, and tap Trust. Turn on Developer Mode (Settings > Privacy & Security > Developer Mode; the phone restarts). The phone appears in Xcode's run destination menu.
4. Choose the phone as the destination and Run (Cmd-R).
5. On first launch the phone refuses an untrusted developer: Settings > General > VPN & Device Management, choose your Apple Account, and trust it. Run again.

Each `xcodegen generate` resets the team to empty, so pick it again after one.

## Checks

Three gates, in this order, all green before a PR. CI runs the same three on every PR into `dev`.

```bash
xcodegen generate                         # 1. generate
swift format lint --strict --recursive .  # 2. format: fails on any unformatted file
xcodebuild test -project Lookout.xcodeproj -scheme Lookout \
  -destination id=<UDID> -derivedDataPath .build/DerivedData \
  CODE_SIGNING_ALLOWED=NO                 # 3. build and test
```

`<UDID>` is an iPhone simulator's id (`xcrun simctl list devices available`); `-destination 'platform=iOS Simulator,name=<device>'` works too. `CODE_SIGNING_ALLOWED=NO` builds for the simulator without a team. Fix formatting with `swift format --in-place --recursive .`.

The format check is Apple's swift-format, which ships inside Xcode 16 and later, so it needs no install. Its configuration is `.swift-format` at the root. It runs in two places, and neither is an Xcode build phase:

- **Pre-commit hook**: `.githooks/pre-commit` lints the staged Swift files (after `git config core.hooksPath .githooks`).
- **CI**: `.github/workflows/ci.yml`, on every PR into `dev` and every push to `dev`. It selects the newest Xcode on the `macos-latest` runner and the newest iPhone simulator it has. A PR merges on green.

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
  - Exception: Settings (`SettingsView`) is a stock grouped list in the system's colours and type, including the system red of its error glyph, as the prototype board draws it. It is system chrome, not a Lookout surface.

### Accessibility

- Every number on screen reads to VoiceOver with its unit in words and its context: give its view an `accessibilityLabel` from `Lookout/Display/Spoken.swift` (`52 degrees`, `0.24 inches`, `5 minutes ago`, `missing`), never the screen's `52°`, `in`, `m` or `—`. Pin the words with a test.
- A chart is one accessibility element with a label, a value and an audio graph (`accessibilityChartDescriptor`) of the snapshot's own values, not a stop for each mark.
- A chart's axis text may stop growing at `accessibility1` when its numbers are also on screen in full size; nothing else caps Dynamic Type.
- Lay out numbers that move at large text sizes with one `AnyLayout` that changes axis on `dynamicTypeSize.isAccessibilitySize`, not `ViewThatFits`: two views swap the elements, and the audit reports the numbers as not scaling.
  - Exception: the live line (`DataAgeNote`) also stacks while its stale chip shows, at every size, because the time and the chip do not fit side by side at phone width. It is the same one layout, so the elements stay the same.
- Stale, offline and now carry words or a shape, never colour alone. An animation the app adds is gated on `accessibilityReduceMotion`; today it adds none.

### iOS conventions

- When an Apple convention drives a choice that a reader new to Xcode would not guess (an entitlement, an `Info.plist` key, a widget timeline rule), a one-line comment or a doc says why.

### Secrets

- The APNs key, the App Store Connect API key and any signing material never enter the repo, including in tests or scripts.
