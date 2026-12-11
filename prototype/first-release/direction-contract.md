---
version: 1
slug: "prototype-index-html"
primary_target: "prototype/first-release/index.html"
related_targets: []
---

# Surface brief: iOS app prototype (HTML mocks)

Scope: throwaway HTML mocks of the native app, drawn at device sizes, to decide the first release's screens and widgets before any SwiftUI. Mode: Operate (the visitor reads conditions at a glance). Platform conventions per iOS HIG.

Audience and job: Matt checking his stations in short glances; a visitor from the consulting site who lands cold on Lookout Post's Overview (no onboarding). Proof: real snapshot values for Lookout Post where the snapshot has them; anything else is a labelled sample.

Constraints: the app decides nothing; every value, finding, tile title and widget view comes from the snapshot. Lookout's DESIGN.md and design-system/ are the visual authority (established world; extension, no concept roll). The structure is pinned by Lookout's Overview: now tile (hero), feature tile, mosaic, zoom.

Unresolved: which tiles the first release draws; Lexend vs SF Pro split; Home Screen name.

## Direction contract

THESIS: Lookout's Overview, translated to iOS rather than ported. It refuses the weather-app default (forecast cards over a sky gradient) and the web-in-a-frame default (web tabs, web header, CSS chevrons standing in for system navigation).

OWN-WORLD: Lookout's world unchanged: slate ground and tiles, data colour only (rain blue, sun gold, temp ramp), one orange now, Lexend for every number and finding, hatch for invalid, no shadows or gradients. iOS supplies the frame: SF Pro for system chrome only (nav bar, menus, buttons), system materials behind bars, SF Symbols only inside system controls.

STORY: Open the app and the current reading of Lookout Post fills the first screen with today against the usual band; the feature says what is happening; the mosaic offers more; any tile zooms. On the Home Screen, a widget gives the same feature in one glance.

FIRST VIEWPORT: iPhone 6.1", dark. Large-title station name (Lookout Post) with a station menu in the nav bar and the live line under it; the now tile fills most of the first screen (display temperature, delta on usual, today against the usual band); the top of the feature tile shows at the fold.

FORM: Extension of the established Lookout Overview (pinned by seed decision 2, structure from Lookout's phone pattern). No concept roll ran: an established-world extension takes none (new-work section 3), so there is no seed. Signature interaction: tile to zoom as a native push or sheet, with edge-swipe back.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
