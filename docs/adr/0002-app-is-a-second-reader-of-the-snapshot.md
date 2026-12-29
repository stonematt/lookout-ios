# The app is a second reader of the snapshot and decides nothing

Status: accepted (2026-12-09, seed decision 3). The version window below is open.

The app is a presentation layer. It reads the same snapshot the Lookout site reads, through Lookout's read functions on Vercel, and draws what the snapshot says. Python in Lookout owns every decision: which reading is the feature, what the widget view is, the gap status, every usual band and every tile title (Lookout ADR-0003). The app never calls Ambient, never reads Storj and holds no Lookout credential. If two readers decided the same thing in Swift and TypeScript, they would drift. With one writer, they agree.

## What the app reads

These are Lookout's documents, keyed by station MAC, rebuilt by the refresh run every 5 minutes:

- the station index, for the list of stations (ADR-0004)
- the dashboard document, which is the full snapshot for one station
- `/current`: Ambient's live reading together with the context block, which carries the widget view
- the event curve of a completed rain event
- the status document, to tell a stale station from a failed run

Lookout's glossary defines each one. The snapshot contract (`lookout/snapshot/model.py`, Lookout ADR-0008) defines its shape and `schema_version`.

## Considered options

- **Read Storj directly through a public linkshare.** Rejected: Lookout ADR-0003 already rejected it for the site. It has no CDN cache, and a read credential in an app binary is a published credential.
- **Compute in the app from the archive or from Ambient.** Rejected: it duplicates the Python pipeline in Swift, and the app and site would disagree.

## Open: the version window

The site accepts `schema_version` N and N−1, and a schema bump ships in two releases (Lookout ADR-0008). That rule assumes a reader that redeploys within minutes. An installed app can stay on an old version for weeks, and App Review delays every fix. Before the App Store listing, Lookout needs:

- client-facing paths under `/api/v1/…` for these documents (Lookout ADR-0007 says the first API for the iOS app starts at v1; none exists for the snapshot yet), and
- a Lookout ADR on how long an old schema version stays readable for the app (seed decisions, "What stays in the Lookout repo").

Tracked in stonematt/lookout#802. Until then, the app reads the site's current paths in development and TestFlight and accepts the same versions the site accepts.

## Consequences

- A value the app wants that the snapshot lacks is a Lookout change: add the field in Lookout (an additive change keeps the version), ship it, then draw it in the app.
- The app has no business logic to test. Its tests decode recorded snapshot documents and check what it draws.
