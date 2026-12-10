# The app is redrawn natively in SwiftUI, with no web view

Status: accepted (2026-12-09, seed decision 2)

The app draws every screen in SwiftUI and every chart in Swift Charts. The Lookout web site's tiles and mosaic are the design reference, not code to reuse. The goal is the best Apple experience, with widgets, the iPad layout and later a Live Activity, and an unlisted App Store listing that must pass full App Review. A wrapped web view would get the site for free but would fail both goals.

## Considered options

- **A web view around the site.** Rejected: it gives no native widgets or Live Activity, feels like a website, and risks App Review rejection as a repackaged site.
- **A cross-platform toolkit.** Rejected: the app targets only Apple platforms, and Mac and Watch come cheaply later from the same SwiftUI code.

## Consequences

- Each tile is drawn twice, once in the site and once in the app. Only the snapshot keeps them in agreement, so neither may compute a value the other cannot see (ADR-0002).
- Visual values come from Lookout's design system tokens, not from the site's CSS.
