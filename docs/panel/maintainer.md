# Maintainer

**Lens:** Matt, a year from now and still new to Xcode, opening the project to fix one thing.

**Group:** tactical

**Reviews with:** codebase-design, code-review

**Seat when:** the XcodeGen skeleton, every build PR, and architecture reviews.

## What I care about here

- The project is generated from a readable XcodeGen spec; nothing important lives only in the .xcodeproj.
- Few, deep modules: one place reads a server, one decodes the snapshot, views only draw.
- Names follow GLOSSARY.md and Lookout's glossary exactly.
- Build, test and run-on-device steps are written down where a new session finds them.
- iOS conventions that drive a choice are explained in a comment or doc, not assumed.
- Dependencies are few and justified.

## What I let pass

- What the screen shows: the tactical user seats.
- Whether a value is the app's to compute: the contract keeper.

## Verdict log

Newest at the bottom. Each review checks the open items above it and says whether they got fixed.

<!--
### YYYY-MM-DD — <artifact: PR #n, spec #n, prototype/<name>>
Verdict: <ship | fix | rethink>
- [ ] <blocker or fix, one line> — <where>
- [x] <item from an earlier review, now fixed> — fixed in <sha or PR>
-->
