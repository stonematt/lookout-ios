# Swarm profile

What this repo answers once for a swarm run. Re-run the gates and the marker probe on every run; those rows go stale.

**Repo** `stonematt/lookout-ios` · base branch `dev` (default) · release branch `main`, which a swarm never touches.

**Ready label** `ready-for-agent`. A parent spec can carry it too: leave the spec out of the queue.

**Read before designing** `CLAUDE.md`, `CONTRIBUTING.md`, `GLOSSARY.md`, `docs/adr/`, `docs/seed-decisions.md`, `PRODUCT.md`.

**Off limits** `stonematt/lookout`: read it, write nothing there.

**Dependency sync** `xcodegen generate`. `Lookout.xcodeproj` and `Lookout/Info.plist` are generated and ignored by git.

**Lanes at once** 3.

**Simulator** Each lane creates its own (`xcrun simctl create <name> "iPhone 18 Pro" <runtime>`), passes its UDID to every command, and deletes it before hand-back. A lane never uses a simulator it did not create.

**Gates**, in this order:

| gate | command | baseline at 7deffc9 (Xcode 27.3, iOS 27.2) |
| --- | --- | --- |
| generate | `xcodegen generate` | ok |
| format | `swift format lint --strict --recursive .` | ok |
| test | `xcodebuild test -project Lookout.xcodeproj -scheme Lookout -destination id=<UDID> -derivedDataPath .build/DerivedData CODE_SIGNING_ALLOWED=NO` | 129 unit tests and 5 UI audits, 202 s |

**Audit failures** An accessibility issue in the test output is a finding: read its element, kind and text size, and do not just run it again. "The audit did not finish", "The app did not show" and "The app was not ready to audit" are not findings about accessibility: look for a stalled app or runner, a screen that never appeared, an animation that never ends, or the system notification that the message names. How the audit waits is in `CONTRIBUTING.md`, Tests.

**CI** The same gates on every PR into `dev`, 9 to 12 minutes. The runner's Xcode can be older than the local one: use no API newer than its SDK. Its Swift compiler has crashed on a method reference passed as a `Binding` setter; use a closure.

**Blast radius** Probed at 7deffc9 with marker files in the temp roots, `~/.config`, `~/Library/Caches`, `~/Library/Developer/Xcode` and `~/Library/Developer/CoreSimulator`: all survived. New tests read no network and write nothing outside the app container.

**Leave unrun** `scripts/refresh-snapshot-copies.sh` (rewrites the checked-in snapshot copies) · any archive, upload or signing command · any command on a simulator the lane did not create.

**Lane server** none. A UI lane launches the app in its own simulator on the snapshot copies (`CONTRIBUTING.md`, "Run against snapshot copies").

**Visual critique** Screenshots with `xcrun simctl io <UDID> screenshot`, in light and dark, at the default and the largest text size.

**Verbs** implement `tdd` · review `code-review` · commit `stone-commit` · merge: the orchestrator runs `gh pr merge`.

**Landing policy** Each ticket is its own PR into `dev`, merged on green CI after both review axes, standards and spec. No AI attribution in commits, PRs or comments. A lane launched with `isolation: "worktree"` cannot be resumed after its merge: its report carries the ticket comment, and the orchestrator posts it.
