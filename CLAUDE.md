# Lookout for iOS

The native iPhone and iPad app for Lookout, a weather station dashboard. The app is a presentation layer. It reads the snapshot that Lookout publishes and draws it in SwiftUI. It decides nothing itself.

A SwiftUI app generated from `project.yml` (XcodeGen); setup and the gates are in `CONTRIBUTING.md`. Decisions so far: `docs/adr/`, then `docs/seed-decisions.md` for the rest.

## Lookout is upstream

`stonematt/lookout` (locally `../lookout`) owns the data, the snapshot contract, the design system and every data and weather term. The two repos share nothing at build time (ADR-0001).

- **Decide nothing in the app.** Which reading is the feature, the widget view, gap status, usual bands and tile titles all arrive in the snapshot (ADR-0002). If a value is missing, the change goes into Lookout as a Lookout issue. Do not compute it in Swift.
- **The contract.** The snapshot shape and `schema_version` rules are in `../lookout/lookout/snapshot/model.py` and Lookout ADR-0008. The endpoints and their caching are in `../lookout/web/server/handlers.ts`. Read them; do not edit Lookout from this repo's work.
- **Stations** come from the station index, never a hardcoded MAC (ADR-0004).
- **Design**: Lookout's `design-system/` and `DESIGN.md`. The app consumes `tokens.json`; iOS additions such as the app icon land in Lookout.
- **Secrets** (APNs key, App Store Connect API key) never enter this repo.

## Workflow

- **Standards**: read `CONTRIBUTING.md` before writing or reviewing Swift. It holds the checks, the test rules and the code standards the review applies.
- **Branching**: feature (`feat/*`, `fix/*`, `docs/*`) → `dev` → `main`. `dev` is the default branch.
- **Distribution**: TestFlight while it is built; the release goal is an unlisted App Store listing, so it gets full App Review.

## Agent skills

### Issue tracker

GitHub Issues on `stonematt/lookout-ios`, through `gh`. Work that needs a snapshot change is filed on `stonematt/lookout` too. Read an issue's brief before working it: a ticket's body, or a triaged issue's Agent Brief comment. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`), categories `bug`, `enhancement` and `refactor`, plus the optional `bse` size label. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the root. Lookout's glossary and ADRs are upstream; this glossary holds only app terms. See `docs/agents/domain.md`.
