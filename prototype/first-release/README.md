# Prototype: the first release's screens and widgets, Dec 2026

An HTML board of the native app, drawn at true point size, to settle the first release before any SwiftUI. Branch `prototype/first-release`: keep it unmerged, as Lookout keeps its `prototype/*` branches. No PR into dev. Decisions it settles go into `PRODUCT.md`, `docs/seed-decisions.md` or an ADR on dev.

- **Board (private artifact):** https://claude.ai/artifact/Qju1DJkJUKGoMnkYzBv8vN (slug `c03f79d5-6b60-4933-bb56-e46766e78fdb`). Republish with `publish_files` in patch mode: `index.html`, `app.js`, the font and `data/*.json`, each served at its path inside this folder.
- **Direction contract:** `direction-contract.md` (from the impeccable skill).
- **Design system:** Lookout's `design-system/` and `DESIGN.md`. Lexend for every number and finding, SF Pro for system chrome only.
- **Data:** `data/` holds copies of the live snapshots from Dec 9, 10:50 pm, Lookout Post (schema v5): `/stations`, `/dashboard`, `/current`, and Salmon Run's dashboard. Refresh by fetching again from https://lookout.stonecover.com. Nothing on the board is a made-up number.

## Decisions (Dec 11)

- First release: the now tile (hero), the rain tile, and one zoom, temperature, with its windows and the whole record. The mosaic is drawn for later releases.
- Station names show as the station index spells them, as on the web.
- iPad tile zoom: a sheet over the dimmed grid. iPhone: a push.
- Rain widget while it rains: the rate and the total. Not drawn yet.
- Dry-spell widget's long-spell state: deferred.
- Fonts as above.

## Raised upstream

On stonematt/lookout#802: the snapshot carries no finding sentences (the board copies the web's wording), and `rain_now.last_rain_ms` and `current.last_rain_ms` disagree (the board uses `rain_now`, as the web's now tile does).

## Not drawn yet

Hatched gaps, a stale or offline snapshot, large Dynamic Type, iPad portrait or Split View, tinted and StandBy widgets, long-press previews.
