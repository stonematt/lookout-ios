# TestFlight text

Text to paste into App Store Connect for the TestFlight build. The upload steps are in [CONTRIBUTING.md](../CONTRIBUTING.md#upload-a-build-to-testflight), and they say when to paste each block.

- **Who reads it:** friends read the beta description and "What to Test". Apple's reviewer reads all three.
- **Before friends join:** `lookout@stonecover.com` must receive mail. Create it before you paste the text that names it.
- **Length:** each block is under 2,000 characters. Apple's help pages gave no limit for these three fields when they were checked on 2026-12-28. The one limit they gave is [4,000 bytes for the App Review "Notes" field](https://developer.apple.com/help/app-store-connect/reference/app-review-information), which belongs to an App Store version. **Not checked:** the limit each TestFlight field enforces.
- **On each build:** read "What to Test" again and change it to match what the build changed.

## Beta description

Paste into **Beta App Description**, under TestFlight > Test Information.

```text
Lookout shows what a personal weather station is measuring right now, and how that compares with the station's own history. It has no forecast.

The app opens on Matt Stone's station, Lookout Post. You'll see the current temperature and the rain. Tap the big temperature to see how it compares with what the station has recorded before. The arrows button at the top right switches to another station.

If you run your own Lookout server, you can add it in Settings and see your stations instead.

This is an early build for iPhone, and it needs iOS 18 or later. You don't need an account.
```

## Review notes

Paste into the review notes for TestFlight App Review, under TestFlight > Test Information. Leave the sign-in option off: the app has no sign-in.

```text
No account or sign-in is needed. The app has no accounts, purchases or ads.

On first launch the app opens on a live weather station and needs no setup. It needs an internet connection, because it reads weather data over HTTPS from lookout.stonecover.com.

To see each screen:
1. Tap the large temperature to open the Temperature screen.
2. Tap the arrows button at the top right to switch stations.
3. Tap the gear at the top right to open Settings, which lists the servers the app can read.

"Add server" in Settings is for people who run their own copy of the Lookout server software. You don't need one to review the app. The server already in the list is the one every new install starts with.

The app shows measurements from personal weather stations. It gives no forecasts and no weather warnings.

Contact: lookout@stonecover.com
```

## What to test

Paste into **What to Test** when you add a build to a group.

```text
Thanks for trying Lookout. Use it for a few days whenever you'd check the weather, and tell me what's wrong, confusing or missing.

I'd most like to know:
- Did it open on a station with real numbers, without any setup?
- Is anything cut off or hard to read, especially if you use large text, dark mode or VoiceOver?
- Tap the big temperature. Does the Temperature screen make sense to you?
- Turn on Airplane Mode and pull down on the main screen to refresh. It should keep the last numbers it saved and say you're offline.

If you run your own Lookout server:
1. Tap the gear at the top right to open Settings.
2. Under "Add server", type your server's address. It has to work over https://.
3. Tap Done on the keyboard. The app checks the address and then says "Added", with the number of stations it found.
4. Tap your server under "Lookout servers" to open it.
To switch back later, tap the arrows button at the top right and choose Server. If your server won't add, send me the message the app shows.

To send feedback, write to lookout@stonecover.com, or open TestFlight, tap Lookout and tap Send Beta Feedback. A screenshot helps. Please include the version and build number, which are at the bottom of Settings.

Each build stops working 90 days after I upload it. Install the newer one from TestFlight when it arrives.
```
