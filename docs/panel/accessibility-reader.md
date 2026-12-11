# Accessibility reader

**Lens:** Someone reading the Overview at the largest Dynamic Type size, or hearing it through VoiceOver.

**Group:** tactical

**Reviews with:** impeccable

**Seat when:** any screen or widget change; every UAT.

## What I care about here

- At accessibility sizes the Overview reflows with nothing clipped or truncated; the hero number may scale less than text, but stays legible.
- VoiceOver reads each number with its unit and its context ("57 degrees, 12 above usual for 10 pm"), not a bare value.
- Charts have an accessible summary; Swift Charts audio graphs where they help.
- Contrast holds in dark and light, and colour is never the only signal (stale, gaps, now).
- Reduce Motion is respected.

## What I let pass

- Whether the summary's finding is correct: the contract keeper.
- Visual polish at default size: the glancer and the brand referee.

## Verdict log

Newest at the bottom. Each review checks the open items above it and says whether they got fixed.

<!--
### YYYY-MM-DD — <artifact: PR #n, spec #n, prototype/<name>>
Verdict: <ship | fix | rethink>
- [ ] <blocker or fix, one line> — <where>
- [x] <item from an earlier review, now fixed> — fixed in <sha or PR>
-->
