# Prototype: the first release's screens and widgets, Dec 2026

An HTML board of the native app, drawn at true point size, to settle the first release before any SwiftUI. Branch `prototype/first-release`: keep it unmerged, as Lookout keeps its `prototype/*` branches. No PR into dev. Decisions it settles go into `PRODUCT.md`, `docs/seed-decisions.md` or an ADR on dev.

- **Board (private artifact):** https://claude.ai/artifact/Qju1DJkJUKGoMnkYzBv8vN (slug `c03f79d5-6b60-4933-bb56-e46766e78fdb`). Republish with `publish_files` in patch mode: `index.html`, `app.js`, the font and `data/*.json`, each served at its path inside this folder.
- **Direction contract:** `direction-contract.md` (from the impeccable skill).
- **Design system:** Lookout's `design-system/` and `DESIGN.md`. Lexend for every number and finding, SF Pro for system chrome only.
- **Data:** `data/` holds copies of the live snapshots from Dec 9, 10:50 pm, Lookout Post (schema v5): `/stations`, `/dashboard`, `/current`, and Salmon Run's dashboard. Refresh by fetching again from https://lookout.stonecover.com. Nothing on the board is a made-up number.

## Decisions (Dec 11)

- First release is iPhone only: Overview (the now tile, the rain tile, sources), the temperature zoom with its windows and the whole record, the station menu, and Settings. The mosaic, iPad and widgets come after it; the iPad and widget frames stay on the board under that heading, not redrawn.
- Settings: reached from a gear in the nav bar (a sheet with Done). "Lookout servers" is a grouped list of the servers the app has visited (host, station count, checkmark on the current one; tap to switch, swipe to delete). Default: https://lookout.stonecover.com. "Add server" takes an address and reads its station index: success adds it to the list; "Could not read a station index" leaves the list unchanged.
- Each server keeps its own last station and its own saved snapshot, so switching back is instant and nothing is dropped. This answers the earlier open question.
- Station menu: the current server's stations, then a nested "Server" submenu of visited servers with the current one checked, so switching servers never needs Settings.
- After the first release: each widget is configured (Edit Widget) with a server from the list and a station, so one Home Screen can show stations from different servers. Not drawn.
- Stale or offline snapshot: follows the web's rule and words (hollow dot, hatched chip, "Stale: 1 h 5 m old", past 15 minutes). Offline adds one line, "Offline. Showing the last saved snapshot." Ages on those frames are samples (the phone clock set after the real last reading).
- Large Dynamic Type (accessibility 3): hero number scales less than text and the stats drop under it; the rain tile's sentence wraps and its meters stack.
- Station names show as the station index spells them, as on the web.
- iPad tile zoom: a sheet over the dimmed grid. iPhone: a push.
- Rain widget while it rains: the rate and the total. Not drawn yet.
- Dry-spell widget's long-spell state: deferred.
- Fonts as above.

## Raised upstream

The stale rule (15 minutes, `STALE_AFTER_MS` in `web/src/format.ts`, and its words) lives only in web TypeScript; the snapshot does not carry it. To raise on Lookout.

On stonematt/lookout#802: the snapshot carries no finding sentences (the board copies the web's wording), and `rain_now.last_rain_ms` and `current.last_rain_ms` disagree (the board uses `rain_now`, as the web's now tile does).

## Not drawn yet

Hatched gaps, iPad portrait or Split View, tinted and StandBy widgets, long-press previews.
