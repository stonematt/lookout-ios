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
- `Lookout/Views/`: views that draw decoded values. `Lookout/Display/Format.swift` formats them; `Lookout/Display/StationTime.swift` turns snapshot timestamps into dates and station-local times, and holds the one rule for a time zone the device does not know (the time shows as missing); `Lookout/Display/DataAge.swift` words the age of the newest reading and holds the stale limit. `Lookout/Display/Spoken.swift` words the same values for VoiceOver. `Lookout/Display/AppVersion.swift` reads the version and build number from the app bundle for Settings.
- `Lookout/Design/`: `Tokens` (from `Resources/tokens.json`) and `Lexend`.
- `Lookout/Resources/PrivacyInfo.xcprivacy`: the privacy manifest. `BundleDeclarationsTests` checks it in the built app, with the encryption declaration and the Lexend license.
- `Lookout/Resources/Assets.xcassets`: the app icon, a checked-in copy of `design-system/assets/app-icon-1024.png` in Lookout. A change to the icon starts in Lookout; copy the new file here unchanged, and name the Lookout commit in the commit message.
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
5. **The privacy manifest**: `PrivacyInfo.xcprivacy` declares `CA92.1`, defaults that only the app itself reads. Add [`1C8F.1`](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype), defaults shared within an App Group, and keep `CA92.1` for the app's standard defaults. Give the widget target a manifest too, and change the reasons `BundleDeclarationsTests` expects. Its tests pass on the old manifest until you do.

Until then the list stays in the standard defaults. The test gate and CI build unsigned (`CODE_SIGNING_ALLOWED=NO`), so those builds carry no entitlement: `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` returns nil there, and a `UserDefaults` suite named for a group lands in the app's own container, where a widget could not read it.

### Run on your iPhone with a personal team

A free personal Apple team can install a local build on your own phone. It expires after 7 days; reinstall to renew. Nothing here is committed: the team ID stays in your local project.

1. Xcode > Settings > Accounts: sign in with your Apple Account. It adds a "Personal Team".
2. In `project.yml`, change `APP_BUNDLE_ID` to a temporary one (for example add your initials). Do this even if Xcode accepts the real one, which is kept for the LLC's team, and do not commit the change. Then run `xcodegen generate`, open `Lookout.xcodeproj`, select the Lookout target > Signing & Capabilities, and pick your Personal Team.
3. Connect the iPhone by cable, unlock it, and tap Trust. Turn on Developer Mode (Settings > Privacy & Security > Developer Mode; the phone restarts). The phone appears in Xcode's run destination menu.
4. Choose the phone as the destination and Run (Cmd-R).
5. On first launch the phone refuses an untrusted developer: Settings > General > VPN & Device Management, choose your Apple Account, and trust it. Run again.

Each `xcodegen generate` resets the team to empty, so pick it again after one.

### Upload a build to TestFlight

These steps go from a clean checkout of `dev` to a build in TestFlight. Every upload is by hand, from Xcode. Steps in Apple's tools were checked against Apple's pages on 2026-12-28; the link is on the step or in the line above its list. **Not checked** marks a step or label that Apple's public pages did not confirm: trust the screen over this text, and correct it here.

What each part waits on:

| Part | Waits on |
| --- | --- |
| First upload | Apple's approval of the LLC's enrollment, the signing team, the app record |
| Friends join | your own week of use with no serious problem, the privacy policy page (stonematt/lookout#807) and its link in Settings, the `lookout@stonecover.com` mailbox, Apple's beta review |

#### Version and build number

Both are set only in `project.yml`, on the Lookout target. Do not change them in Xcode: the next generate overwrites it.

- `MARKETING_VERSION` is the version. TestFlight starts at 0.1.0, and 1.0 is kept for the App Store.
- `CURRENT_PROJECT_VERSION` is the build number. It goes up by one on each upload and never goes back. The first upload uses the 1 that is there. Apple needs a [new, higher number for each build of a version](https://developer.apple.com/library/archive/technotes/tn2420/_index.html) (an archived page).

#### First time only

Do these once, after Apple approves the enrollment.

1. **Accept the agreement.** The Account Holder signs the latest agreement in the Business section of App Store Connect. You [cannot add an app before that](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app).
2. **Register the bundle identifier.** In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), click Identifiers, then the add button (+). Select App IDs and click Continue, then Continue again. Type a description, select Explicit App ID, and enter `com.stonecover.lookout`. Select no extra capabilities. Click Continue, then Register. ([Apple: register an App ID](https://developer.apple.com/help/account/identifiers/register-an-app-id))
3. **Create the app record.** In App Store Connect, open Apps, click the add button (+) and choose New App. Fill in the dialog and click Create. ([Apple: add a new app](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app); [field rules](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information))
   - Platform: iOS.
   - Name: `Lookout Weather Station`, the working store name. You can edit it until you submit the app to App Review. **Not checked:** whether the name is free. If it is taken, choose another and update decision 9 in `docs/seed-decisions.md`.
   - Primary language: English (U.S.).
   - Bundle ID: `com.stonecover.lookout`. It must match `project.yml`, and it [cannot change after the first upload](https://developer.apple.com/documentation/xcode/preparing-your-app-for-distribution).
   - SKU: an ID that customers never see, for example `lookout-ios`. It cannot change later.
   - User Access: Full Access.
   - **Not checked:** the exact labels of the name, language, bundle ID and SKU fields.
4. **Add your Apple Account to Xcode.** Xcode > Settings > Accounts, with the account that belongs to the LLC's team. **Not checked:** the name of that settings pane.

#### Each upload

1. **Generate the project.** Run `xcodegen generate`, then open `Lookout.xcodeproj`. Generating clears the signing team every time.
2. **Pick the signing team.** Select the Lookout target > Signing & Capabilities, expand Signing, and choose the LLC's team from the Team menu, not your Personal Team. Check that the Bundle Identifier is `com.stonecover.lookout`. The team ID is never committed: leave `DEVELOPMENT_TEAM` empty in `project.yml`. ([Apple: assign a team](https://developer.apple.com/documentation/xcode/preparing-your-app-for-distribution))
3. **Raise the build number.** Skip this on the first upload. After that, add one to `CURRENT_PROJECT_VERSION` in `project.yml`, then repeat steps 1 and 2, because the new number reaches Xcode only through a generate. To do them once, make this edit before step 1. Merge the change into `dev` like any other.
4. **Archive.** Choose Any iOS Device in the run destination menu, not a simulator, then Product > Archive. The archive opens in the Organizer. ([Apple: create an archive](https://developer.apple.com/documentation/xcode/creating-an-archive-of-your-app); the destination's name is from Xcode 27.3)
5. **Upload.** In the Organizer, select the archive and click Distribute App. Choose App Store Connect and click Distribute. Do not choose TestFlight Internal Only: [that build can never go to friends](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers). ([Apple: distribute your app](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases))
   - Apple [emails you when the build is processed](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds).
   - Compare the build number in App Store Connect with `project.yml`. Xcode [can change it during an upload](https://developer.apple.com/documentation/xcode/preparing-your-app-for-distribution). If they differ, put the uploaded number in `project.yml`, so the next one goes up from there.
   - App Store Connect should not ask about encryption, because the project [declares that it uses no non-exempt encryption](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations). If the build shows [Missing Compliance](https://developer.apple.com/help/app-store-connect/reference/app-uploads/app-build-statuses), the declaration did not reach the build: fix that in `project.yml`. **Not checked:** that a TestFlight upload skips the question.
6. **Assign testers.** Yourself first, then friends, as below.

A build expires [90 days after you upload it](https://testflight.apple.com/), and then it no longer opens. Upload a new one before that, even if nothing changed.

#### Testers

The text to paste is in [docs/testflight.md](docs/testflight.md).

**You (internal testing).** Internal testers are [users on the LLC's App Store Connect account](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers), up to 100.

1. In Apps, select the app and open the TestFlight tab. Click the add button (+) next to Internal Testing and name the group. Select "Enable automatic distribution", so each upload reaches you with no further step, and click Create.
2. In the group, click Invite Testers, select yourself and click Add.
3. If a build is not in the group, click Add Builds and choose it.
4. Install the TestFlight app on your phone, open the invitation email there and tap View in TestFlight. Tap Accept, then Install. ([Apple: TestFlight](https://testflight.apple.com/))

**Friends (external testing).** Start when everything in the "Friends join" row above is done, except Apple's beta review: step 3 asks for that. Apple requires the internal group to exist first. ([Apple: invite external testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers))

1. In the TestFlight tab, under Additional, click [Test Information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information). Paste the beta description, enter `lookout@stonecover.com` as the Feedback Email, fill in your contact information, and paste the review notes. **Not checked:** the labels of the contact, sign-in and review notes fields, and whether there is a privacy policy field. If there is one, enter `https://lookout.stonecover.com/privacy`.
2. Click the add button (+) next to External Testing, name the group and click Create.
3. In the group, click Add Builds, select the build and click Add. Paste the "What to Test" text and click Submit Review. The first build gets a full review; later builds of the same version might not.
4. Click the add button (+) next to Testers and add each friend by email address, Kurt first.
5. For each later build, repeat step 3. The button may say Start Testing when no review is needed.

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
- **`Lookout.xctestplan` lists the test targets.** A new test target goes there as well as in `project.yml`, with its identifier from the generated project. The plan turns test timeouts on, at 10 minutes for the whole test. An accessibility audit then gets that allowance as its time limit; without it, Xcode stops an audit after 15 seconds, which a CI runner can overrun.
- **Every accessibility audit goes through `audit(_:size:)`** in `AccessibilityAuditTests`. It waits until the screen stops changing and no system notification covers the app, because the audit measures contrast on a screenshot. The wait compares the app's elements; take no `XCUIScreen` screenshot in a UI test, because one that times out ends the test there, and `XCTExpectFailure` turns that into a pass. An issue fails the test with the element, the kind of issue and the text size. It passes only what its comment names: the system's nav bar buttons, and contrast in Settings.
- **The audits see a fixed age, not the date.** Each fixtures launch in `AccessibilityAuditTests` reads a temporary copy of the live snapshot copies whose newest reading is 1 d 9 h old. The Overview audits check that the stale chip says so before they audit. At "19 d 10 h" the audit reports "Text clipped" on the stale chip, and #47 asks whether that is real.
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
