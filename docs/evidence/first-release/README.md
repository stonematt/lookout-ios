# First release: simulator evidence

Evidence for the first release of Lookout for iOS (spec #3), taken on a simulator.

- **Commit**: `dev` at c49c99e (every ticket of the spec has merged).
- **Simulator**: iPhone 18 Pro, iOS 27.2, created for this check and deleted after.
- **Date**: 2026-12-11.
- **Gates, run on that commit by a separate link of the swarm**:
  - `xcodegen generate`: ok.
  - `swift format lint --strict --recursive .`: exit 0, no findings.
  - `xcodebuild test` (unit and UI-test targets, `CODE_SIGNING_ALLOWED=NO`): **TEST SUCCEEDED**. 129 unit tests in 14 suites passed (Swift Testing); 5 UI tests passed (`AccessibilityAuditTests`: Overview, Offline, Could not refresh, Temperature zoom, Settings).
- **Screenshots**: each in dark and light (`-dark`, `-light`), PNGs shrunk to 1200 px on the long side. Every one was looked at before it was kept. They were taken with the DEBUG launch arguments in `CONTRIBUTING.md`. `-LookoutFixtures` serves `LookoutTests/Fixtures/live` copies, which are days old, so those screens show the stale note.

## Stories

| # | Story (spec #3) | Screenshots | Tests that pin it | PRs |
| --- | --- | --- | --- | --- |
| 1 | Open the app, see the now tile and rain tile with no setup | `overview-live-*` (live server, no arguments), `overview-fixtures-*` | `AppModelTests.loadsTheDefaultStationsSnapshot`, `readsTheCurrentPaths`; `SnapshotDecoderTests.readsTheNowTileValuesOfTheLiveSnapshot`; `RainTileTests.drawsTheLastThreeHoursAfterRainStopped`, `drawsTheLastThreeHoursWhileRaining`; `FormatTests.roundsTemperaturesToWholeDegrees`; `AccessibilityAuditTests.testOverview` | #5 (PR 13), #6 (PR 15), #18 (PR 19) |
| 2 | Tap the temperature, see the zoom: windows and whole record; back returns | `temperature-zoom-*` | `TemperatureZoomTests.listsTheUsualRangeTheShownWindowsAndTheWholeRecordInOrder`, `drawsEachWindowWithTheSnapshotsValues`, `placesNowInTheWholeRecordAsTheSnapshotSays`, `drawsTheUsualBandByHour`, `drawsTodayFromTheRibbonSlotsOfTheSnapshotsToday`; `AccessibilityAuditTests.testTemperatureZoom` | #7 (PR 14) |
| 3 | Pick another station from the nav-bar menu; Overview reloads; names as the index spells them | `station-menu-*` | `StationMenuTests.showsEachStationNameAsTheIndexSpellsIt`, `namesAnUnnamedStationByTheEndOfItsMACAsTheWebDoes`, `pickingAStationHandsItOn`; `AppModelTests.listsTheStationIndexForTheMenu`, `pickingAStationLoadsItsSnapshot`, `theLastChoiceSurvivesARelaunch` | #8 (PR 16) |
| 4 | Type a server address in Settings; it is added if its station index reads, otherwise an error and no change | `settings-*` (the list and the add field; typing is not shown) | `ServerListTests.aServerThatAnswersWithAStationIndexIsAdded`, `aServerThatAnswersWithSomethingElseIsNotAdded`, `aServerThatDoesNotAnswerIsNotAdded`, `aServerThatAnswersWithAnErrorIsNotAdded`, `anHTTPAddressIsRefusedWithoutAReadAndSaysWhy`, `aListedServerIsNotAddedTwice`; `AccessibilityAuditTests.testSettings` | #10 (PR 20) |
| 5 | Old snapshot says how old; offline shows the last saved snapshot and says so | `overview-fixtures-*` (stale note), `offline-*`, `could-not-refresh-*` | `DataAgeTests.theStaleLimitIsFifteenMinutes`, `aStaleReadingSaysHowOld`, `daysOldCountsDaysAndHours`; `AppModelTests.offlineShowsTheLastSavedSnapshotAndSaysSo`, `aServerErrorKeepsTheSavedSnapshotAndSaysItCouldNotRefresh`, `launchShowsTheSavedSnapshotBeforeTheServerAnswers`; `SnapshotStoreTests.keepsASnapshotPerStation`; `AccessibilityAuditTests.testOffline`, `testCouldNotRefresh` | #9 (PR 17), #22 (PR 24) |
| 6 | At a large Dynamic Type size the Overview reflows, nothing clipped | `largest-type-overview-*`, `largest-type-zoom-*`, `largest-type-settings-*` (accessibility-extra-extra-extra-large) | `AccessibilityAuditTests.testOverview`, `testTemperatureZoom`, `testSettings` (accessibility audits); `RainTileTests.drawsShorterWithoutTheChart` | #11 (PR 21), #23 (PR 25) |
| 7 | Switch between visited servers from the station menu; each opens on its last station and shows its saved snapshot while loading | `station-menu-*` (the Server row, with its submenu closed) | `ServerListTests.switchingOpensTheOtherServersDefaultStation`, `eachServerOpensOnItsLastStationWithItsSavedSnapshotWhileTheNewOneLoads`, `theOpenServerSurvivesARelaunch`, `aReadFromTheServerLeftNeverDrawsOverTheServerSwitchedTo`; `StationMenuTests.pickingAnotherServerOpensIt`; `AppModelTests.theLastChoiceBelongsToItsServer` | #10 (PR 20), #8 (PR 16) |

## What this evidence does not show

- **Nothing was installed on a phone.** There is no signing identity and no paired phone. Everything here ran unsigned on a simulator.
- **The station menu's nested Server submenu and the add-server typing** need a tap or typing, which `simctl` cannot do. `station-menu-*` shows the open menu with the Server row; `settings-*` shows the empty add field. Unit tests cover the submenu choice and the add-server flow (`StationMenuTests`, `ServerListTests`).
- **The App Group is not wired.** The simulator build is unsigned, so the shared server list that widgets will read later is not exercised.
- Navigation back from the zoom and the tap into it are not shown; `-LookoutTemperatureZoom YES` opens the zoom directly.
- The live screenshots (`overview-live-*`) show whatever the live server held at 14:34 on 2026-12-11.
- The largest-type screens show the top of each scrolling screen; the rest sits below the fold.
- All launch arguments behaved as `CONTRIBUTING.md` describes. One blank frame on the first dark-mode zoom capture was retaken.
