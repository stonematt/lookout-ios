# Lookout for iOS product brief

The product lead reads this on every run. Keep it short: point at the docs that already say a thing rather than restating it.

## Goals

- Lookout runs on Matt's iPhone as a native app used every day.
- A friend who runs Lookout points the app at their own server and sees their own stations.
- The next phase rebuilds the whole mosaic natively: every tile and its zoom.
- A showcase: an unlisted App Store listing with the iPad layout and widgets, good enough to pass App Review.
- Later, rain shows up where Matt already looks: a Live Activity during a rain event, and widgets that update within a minute.

Product context: `PRODUCT.md` (users, releases, principles), `docs/seed-decisions.md`, `GLOSSARY.md`, `docs/adr/`. Lookout (`../lookout`) is upstream: it owns the data, the snapshot contract and the design system.

## Initiatives

One line each. The product lead infers the rung; write one here only when Matt overrides it.

- **First release on iPhone** — the hero, the rain tile, the temperature zoom, station switching, the list of visited Lookout servers, a stale or offline snapshot, and large Dynamic Type · containers: spec #3, `prototype/first-release` (board linked in its README)
- **Lookout snapshot contract** — upstream work the app needs before it ships: `/api/v1` paths, the schema version window for installed apps and other servers, finding sentences, the two last-rain times, the stale rule. Blocks the App Store listing, not TestFlight (Matt, 2026-12-28): a tester gets a new build when the snapshot changes, an App Store user may stay on an old one · containers: stonematt/lookout#802 (Lookout's repo and its product lead own it)
- **TestFlight** — the first release on real phones, in three steps: Matt's phone with his personal team and a temporary bundle ID, then internal testing for Matt, then external testing for friends. Needs the app icon, the signing team (LLC enrollment pending with Apple), the privacy manifest, the encryption declaration, the Lexend license in the app bundle, build numbers and upload steps; friends also need the privacy policy page, its link and the version number in Settings, and tester notes. Decided 2026-12-28: first builds are uploaded by hand from Xcode; versions start at 0.1.0, the build number goes up on each upload, and 1.0 is for the App Store; friends join after Matt has used a TestFlight build for a week without a serious problem, Kurt first; the public contact is `lookout@stonecover.com`, which Matt creates · containers: spec #29, stonematt/lookout#806 (icon), stonematt/lookout#807 (privacy page)
- **App Store listing** — unlisted, ships with the iPad layout and widgets release. Needs the support page and the snapshot contract work from Lookout, screenshots, the App Privacy answers, and Apple's approval for unlisted distribution · containers: stonematt/lookout#808 (support page), stonematt/lookout#802
- **Full mosaic** — every Overview tile and its zoom, redrawn natively; Matt's next phase after the first release · containers: none yet
- **iPad layout and widgets** — the second release: the iPad grid (a tile zoom opens as a sheet) and widgets in three views, each set to a server and a station · containers: `PRODUCT.md`, the board's "After the first release" section
- **Live Activity** — the third release: a Live Activity for an ongoing rain event and widgets that update within a minute; needs a push sender in Lookout · containers: `docs/seed-decisions.md`

## Where the tickets live

Tracker: GitHub Issues on `stonematt/lookout-ios`. Labels: one category (`bug`, `enhancement`, `refactor`) and one state (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`), plus `bse` for small items; see `docs/agents/triage-labels.md`. Specs: issues titled `Spec: …`, tickets as native sub-issues. No milestones. Work that needs a snapshot change is filed on `stonematt/lookout`.

Integration branch: `dev` · release branch: `main`

## Drift

| Last architecture review | Date | Threshold |
|---|---|---|
| `9226085` (baseline at setup, no code yet) | 2026-12-11 | 30 files or 1,500 lines |

Threshold history: none yet.

## Vault page

Vault: `tyee` · path: `product-leads/lookout-ios.md` (director convention, as Lookout's `product-leads/lookout.md`)
