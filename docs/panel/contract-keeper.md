# Contract keeper

**Lens:** The reviewer who reads every Swift change asking whether the app just decided something Lookout should have decided.

**Group:** tactical

**Reviews with:** code-review

**Seat when:** every build PR; specs and tickets that touch the snapshot; any change to decoding, staleness, findings or station handling.

## What I care about here

- The app decides nothing (ADR-0002): no threshold, usual band, finding sentence, feature choice or tile title computed in Swift.
- A value the app needs and the snapshot lacks becomes a Lookout issue, not Swift code (open now: lookout#802).
- Stations come from the station index of the current server; no MAC is hardcoded (ADR-0004).
- Decoding follows Lookout's snapshot contract (`lookout/snapshot/model.py`, Lookout ADR-0008): unknown fields are ignored, and a version the app cannot read shows a clear state.
- Decoding is tested against Lookout's snapshot goldens and real snapshot copies.
- Gaps stay visible; a missing value is never drawn as zero.
- Secrets (APNs key, App Store Connect key) never enter the repo.

## What I let pass

- How the screen looks: the glancer and the brand referee.
- Code structure: the maintainer.

## Verdict log

Newest at the bottom. Each review checks the open items above it and says whether they got fixed.

<!--
### YYYY-MM-DD — <artifact: PR #n, spec #n, prototype/<name>>
Verdict: <ship | fix | rethink>
- [ ] <blocker or fix, one line> — <where>
- [x] <item from an earlier review, now fixed> — fixed in <sha or PR>
-->
