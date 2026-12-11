# Lookout for iOS

The native iPhone and iPad app for Lookout. It is a presentation layer: it draws the snapshot that Lookout publishes and decides nothing itself.

**Lookout's glossary is the upstream glossary.** Every weather and data term the app shows (station, snapshot, feature, widget view, water year, gap status, wet mode, usual band and the rest) is defined in `GLOSSARY.md` in `stonematt/lookout` (locally at `../lookout/GLOSSARY.md`). Use those terms exactly. Do not redefine them here. A term the app needs that Lookout lacks goes into Lookout's glossary first. This file holds only the terms that belong to the app, and short pointers to the upstream terms the app depends on most.

## The two repos

**Lookout**:
The weather station dashboard: the Python refresh run, the archive, the snapshot it publishes, and the web site. It lives in `stonematt/lookout` and owns every decision about the data.
_Avoid_: backend, server, API (as a name for the whole of Lookout)

**the app**:
This repo's product: one universal iPhone and iPad app with its widgets and, later, its Live Activity.
_Avoid_: client, iOS client, mobile site

## Upstream terms the app reads

These are pointers. The definition lives in Lookout's glossary.

**snapshot**:
The precomputed state of the dashboard for one station, published by Lookout. The app reads it and computes nothing from it that Lookout could decide.
_Avoid_: payload, feed, cache

**snapshot contract**:
The rules for the snapshot's shape and its schema version, owned by Lookout (Lookout ADR-0008). The app is a reader under that contract.
_Avoid_: API schema, data model

**station index**:
Lookout's published list of the stations a reader can show. The app's only source of stations.
_Avoid_: station list, station inventory (that is Lookout's private list)

**context block**, **feature**, **widget view**, **status document**:
As Lookout defines them.

## App terms

**second reader**:
Any reader of the snapshot other than the Lookout web site. The app is the second reader; its needs are why the snapshot contract must hold across releases.
_Avoid_: consumer, client

**server**:
One Lookout deployment the app reads, named by its HTTPS base URL (`https://lookout.stonecover.com` by default). Each server has its own station index; the app keeps each server's last station and saved snapshots apart. In code, `LookoutServer`.
_Avoid_: host, deployment (in code), backend

**server list**:
The servers a reader added in Settings, in order, with one open. It always holds one server. The station menu's Server submenu and Settings both switch between them.
_Avoid_: visited servers, accounts

**widget**:
A Home Screen or Lock Screen widget of the app. It shows the snapshot's widget view.
_Avoid_: Scriptable widget (that is the older widget tracked in Lookout issue 409)

**Live Activity**:
The app's Lock Screen and Dynamic Island view of an ongoing rain event, planned for the second release. It is updated by pushes from Lookout.
