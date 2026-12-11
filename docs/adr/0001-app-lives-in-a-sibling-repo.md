# The app lives in its own repo, beside Lookout

Status: accepted (2026-12-09, seed decision 1)

The app is built in `stonematt/lookout-ios`, not inside `stonematt/lookout`. The two share nothing at build time: Lookout is Python and TypeScript, deployed by cron and Vercel, while the app is Swift, shipped through TestFlight and App Review on Apple's clock. One repo would tie each release train to the other's checks and review. The only coupling is the snapshot contract (ADR-0002).

## Consequences

- A change the app needs in the data goes into Lookout as a Lookout issue and release. It is never patched around in the app.
- Lookout keeps what both readers share: the snapshot contract, the design system (`design-system/`, `DESIGN.md`, `tokens.json`), the push sender for the second release, and the privacy policy page.
