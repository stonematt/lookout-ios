# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack

SwiftUI and Swift Charts, one universal iPhone and iPad app with WidgetKit widgets (ADR-0003). Built from an XcodeGen spec (planned, not yet set up). Design prototypes are throwaway HTML mocks at device sizes.

## Users

- **The station operator (Matt)**, who checks his stations several times a day, mostly on a phone, in short glances between other things. Friends he shares the app with through TestFlight see the same stations unless they set their own server.
- **A friend with their own Lookout** (Kurt, for one), who types their Lookout server's address into Settings and sees their own stations.
- **A visitor** who arrives from Matt's consulting site through the unlisted App Store listing, and App Review. They own no station. For them the app is mostly marketing: a showcase of the work. They get no separate onboarding. The app opens on the default station, Lookout Post, as the web site does, and that view is the pitch.

## Product Purpose

The native Apple version of Lookout, the dashboard for Matt's Ambient Weather stations. It answers "what is it doing outside right now, and how usual is that?" in a glance, on the Home Screen and Lock Screen as well as in the app. Success is a widget glance that gives current conditions in context, and an app that feels made for the iPhone and iPad, not a wrapped web site.

## Positioning

The same as Lookout's: this station's own measured, hyperlocal record since February 2023, with rain modelled as discrete rain events and almanac comparisons against earlier years. A generic weather app cannot show this. The app adds what only a native app can: widgets, and later a Live Activity for an ongoing rain event.

## Operating Context

- On iPhone: short glances. The app opens on the default station's Overview.
- On iPad: a full-screen view to read at leisure, like Lookout's desktop grid.
- Widgets on the Home Screen and Lock Screen show the snapshot's widget view. iOS decides when they refresh.
- Station switching lists the stations in the current Lookout server's station index, and switches between the servers the app has visited. The default server is lookout.stonecover.com.

## Capabilities and Constraints

- **A presentation layer.** The app draws the Lookout snapshot and decides nothing (ADR-0002). Every value, finding, tile title and widget view comes from Lookout.
- **First release, iPhone only:** the Overview (hero and rain tile; the mosaic waits), one tile zoom (temperature, with its windows), station switching, and Settings with the list of Lookout servers the app has visited (the station menu switches between them). It shows a stale or offline snapshot plainly, and it works at large Dynamic Type sizes. The goal is the app on Matt's phone.
- **Second release:** the iPad layout (a tile zoom opens as a sheet), and widgets in three views: rain_event, dry_spell and temperature_ranges. Each widget is set to a server and a station.
- **Third release:** a Live Activity for an ongoing rain event, and widgets that update within a minute.
- Measured data only, no forecast. Imperial units. Station-local time. A gap in the record stays visible. These are Lookout's rules (Lookout `PRODUCT.md`).
- **Open:** the Home Screen name and the minimum iOS version.

## Brand Commitments

Lookout's brand applies in full: see Lookout's `PRODUCT.md` and `DESIGN.md`, and its `design-system/`. The name is "Lookout". The binding references are Dark Sky's presentation and the Financial Times' data storytelling. It uses quiet slate tiles, data colour only, one orange "now", Lexend, and dark and light themes held to the same contrast rules. It is not a weather app: it has no forecasts.

## Evidence on Hand

- Lookout's live snapshot documents for Lookout Post and Salmon Run, and Lookout's snapshot goldens.
- The Lookout Prototypes canvas (Nov 2026): phone directions A, B and D, the desktop tiles, the macOS widgets (row E) and the phone pattern (row F). It uses made-up sample numbers. https://claude.ai/artifact/3L81ndVLwwTKZP1jE4Ecmp
- There is no forecast data, and none may be fabricated. Prototype numbers must be real snapshot values or clearly marked samples.

## Product Principles

Lookout's five principles apply unchanged: lead with now, then the season, then usual; promote what is happening; every finding shows its evidence, at every size; honest about the record; method one tap away. Two more apply to the app:

1. **Native, not ported.** Each surface uses the platform's own patterns (widgets, the iPad layout, later the Lock Screen) rather than reproducing a web page.
2. **The default station is the showcase.** A cold open lands on Lookout Post's Overview with nothing in the way.
