# Seed decisions

Decided by Matt with the Lookout product lead on 2026-12-09; decisions 5 and 8 updated on 2026-12-11; decision 9 added on 2026-12-28. These are the starting point for this repo. Turn each into a glossary term, an ADR or a spec as the work reaches it; until then this file is the record.

Recorded so far: decision 1 is ADR-0001, 2 is ADR-0003, 3 is ADR-0002 and 4 is ADR-0004 (in `docs/adr/`). The app's terms are in `GLOSSARY.md`.

## What this is

A native iOS app for Lookout: one universal app for iPhone and iPad, with Home Screen and Lock Screen widgets and, later, Live Activities. The goal is the best Apple experience, not a wrapper around the web site.

## Decided

1. **Sibling repo.** The app lives here, not in `stonematt/lookout`. The two share nothing at build time, and App Store review runs on a different clock from the web release train.
2. **Native, redrawn.** SwiftUI and Swift Charts. The web tiles and the mosaic are the design reference, not code to reuse. No web view shell.
3. **The app is a second reader of the snapshot.** It reads the same published snapshot the site reads and decides nothing itself. Python in the Lookout repo owns every decision (Lookout ADR-0003). The app draws what the snapshot says.
4. **Stations come from the station index.** The app reads its station list from `snapshot/stations.json` and never hardcodes a MAC. This keeps "bring your own station" open without a rewrite.
5. **Audience at launch: Matt and friends.** The app keeps a list of the Lookout servers it has visited and reads one at a time; the default is lookout.stonecover.com, with Matt's stations. Each widget is set to a server and a station. A friend who runs their own Lookout types its address and sees their stations. Any Ambient Weather owner adding a station without running Lookout is a later product, kept open, not built now.
6. **Distribution.** TestFlight while it is built. The release goal is an unlisted App Store listing, linked from Matt's consulting site as a workbench piece. So it gets full App Review, and a visitor with no station must get a complete experience from Matt's stations alone. Polish and the iPad layout matter.
7. **Seller: the LLC.** The Apple Developer account is an organization account for Matt's LLC. Enrollment (D-U-N-S, verification) is company administration and is tracked in Lithos, not here. This repo records only what it consumes: Team ID, bundle identifier, App Group.
8. **Three releases.**
   - **First, iPhone only:** the Overview (hero and rain tile; the mosaic waits), one tile zoom (temperature, with its windows), station switching, and a list of visited Lookout servers in Settings. Handles a stale or offline snapshot and large Dynamic Type. Needs no change to the Lookout backend beyond the endpoint work on lookout#802.
   - **Second:** the iPad layout and widgets that refresh by fetching the snapshot on the system schedule.
   - **Third:** a Live Activity for an ongoing Rain Event (rate, total, duration), and widgets that update within a minute. Needs a push sender in the Lookout repo.
9. **Names and bundle identifier** (2026-12-28). The bundle identifier is `com.stonecover.lookout`; Apple locks it after the first upload. The Home Screen name is "Lookout". The working App Store name is "Lookout Weather Station", to confirm when the app record is created. Ambient Weather is another company's brand, so it stays out of the name.
10. **Secrets stay out of the repo.** The APNs key and the App Store Connect API key live with Matt's other credentials.

## What stays in the Lookout repo

- The snapshot contract. Lookout readers accept schema versions N and N−1 (Lookout ADR-0008). An installed app updates slower than the site, so that rule needs a new ADR there before the App Store listing (2026-12-28: TestFlight does not wait on it).
- The push sender for the third release: the refresh run sends APNs pushes, and device tokens are stored somewhere. This is the first per-device state Lookout keeps; it needs its own ADR there.
- The design system (`design-system/`, `DESIGN.md`). The app icon and iOS additions land there; this repo consumes `tokens.json`.
- The privacy policy page, served from lookout.stonecover.com.

## Open

- Minimum iOS version.
- Whether the Scriptable widget (Lookout issue 409) retires when the app's widgets ship.
- How each first-release tile maps to Swift Charts.
- Mac and Watch: cheap later from the same code, not planned.

## Blocked on Matt

- Apple Developer enrollment as the LLC. Needed for TestFlight and push. Simulator work and an install on Matt's own phone with a personal team do not wait on it.

## Read in the Lookout repo first

`CLAUDE.md`, `GLOSSARY.md`, `PRODUCT.md`, `DESIGN.md`, `design-system/README.md`, `docs/adr/` (0003 snapshot, 0006 station inventory, 0008 schema versions, 0009 Feature Rule), `lookout/snapshot/model.py` and `web/src/snapshot.ts` for the contract, and `web/src/` for how the site draws each tile. Use the Lookout glossary's terms exactly.
