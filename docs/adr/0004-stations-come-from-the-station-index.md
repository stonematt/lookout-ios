# Stations come from the station index

Status: accepted (2026-12-09, seed decision 4)

The app gets its list of stations from Lookout's station index and never hardcodes a station's MAC. At launch the index holds Matt's stations (Lookout Post, Salmon Run), and the app shows those. Reading the index keeps "bring your own station" open as a later product without a rewrite, and a station Lookout adds or drops reaches the app with no app release.

## Consequences

- The default station is the first station the app shows, as in Lookout's glossary. The app does not pin one.
- A visitor with no station of their own gets a complete app from the stations in the index. App Review depends on this.
