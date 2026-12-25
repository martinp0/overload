# Overload for iPhone and Apple Watch

A native SwiftUI companion to the Overload web app: log sets on your wrist with a HealthKit
workout session, and keep the same history as the browser through the web app's backup file.

> **Status:** source only. It hasn't been compiled yet (it was written without Xcode). Generate
> the project and build it on a Mac before using it.

## What it does

**Apple Watch**
- Start a saved workout, repeat one of your last five, or start an empty one and add exercises
  by muscle.
- Log each set on the wrist. Tap weight, reps or seconds and turn the Digital Crown. Each set is
  prefilled with what you lifted last time. Tick it to save it and start the rest timer, which
  taps your wrist when the rest is over.
- Runs an `HKWorkoutSession` (traditional strength training) for live heart rate and active
  energy, and saves the workout to Health/Fitness when you finish.
- The workout in progress is saved after every change, and the HealthKit session is recovered if
  the app gets relaunched.
- Finished workouts go to the iPhone with `WCSession.transferUserInfo`, which queues them until
  the phone is reachable.

**iPhone**
- History with sets, volume, duration, heart rate, energy and records. Records are recomputed
  with the same rules as `detectRecords()` in `js/engine.js`.
- Saved workouts (templates), which are pushed to the Watch. Any past workout can be saved as one.
- **Import backup** / **Export backup** using exactly the JSON from the web app's
  *Settings → Export backup*. Import can either add only new workouts (matched by id) or replace
  everything, like the web app does. Export can be imported back in the browser.
- Home Screen and Lock Screen widgets (small, medium, and accessory families) show this week's
  workout count against a target of 3, the weekly streak, and the last or today's workout.
  **Start workout** opens the Saved tab through `overload://start`. The widget is free; Overload
  Pro still only gates extra saved workouts and older history. After generating the Xcode project,
  enable the App Group `group.cz.martinpohl.overload` for `cz.martinpohl.overload` and
  `cz.martinpohl.overload.widgets`.

## Overload Pro (in-app purchase)

StoreKit 2, iPhone only (`iOS/Store/`). Products: `cz.martinpohl.overload.pro.monthly`,
`cz.martinpohl.overload.pro.yearly` (auto-renewable, one group) and
`cz.martinpohl.overload.pro.lifetime` (non-consumable). Prices come from the App Store.
Free tier (`Shared/ProGate.swift`): 3 saved workouts and the last 3 months of history in the list.
Older workouts are kept and always exported. Restore purchases and the paywall are on the Data tab.

## Data compatibility

There's no backend. The web app keeps everything in `localStorage`, so the native apps use the
same backup format (`{ app: "overload", version: 1, settings, history, templates, custom, prefs }`):

- Workouts, sets, templates and custom exercises use the same fields and ids (`uid()` format).
- `settings` and `prefs` are carried through unchanged, and the unit (kg/lb) is read from them.
- Workouts logged on the Watch get one extra optional key, `health` (`activeKcal`,
  `avgHeartRate`, `maxHeartRate`). The web app ignores it.
- The exercise library comes from `js/data.js` through `Shared/Resources/exercises.json`. After
  changing `js/data.js`, regenerate the file with `node apple/scripts/export-exercises.mjs`.

## Build

```sh
brew install xcodegen
cd apple
xcodegen generate
open Overload.xcodeproj
```

Pick your team under *Signing & Capabilities* for the iPhone, Watch and widget targets, then run
the `Overload` scheme on an iPhone paired with a Watch. The Watch app and the widget extension
are embedded in the iPhone app. Confirm the widget on a device or simulator: this tree is written
so it can be compiled on macOS with Xcode; Linux cannot build WidgetKit.

Snapshot unit tests (serialization, week count, streak, empty state, deep links) run with
`cd apple && swift test`. The same file is the `OverloadTests` target after `xcodegen generate`.

`Debug` and `Release` are the current-SDK builds. They do not define `SIRI_AI_DEVELOPER_PREVIEW`,
so `LastWorkoutIntent` and `WeekSummaryIntent` stay ordinary App Shortcuts.

`SiriAIPreview` is `Release` plus that flag. It compiles `@AppIntent(.tool)` on both intents.
Generate the project and archive that configuration only with **Xcode 27.3** (the iOS 27.3 SDK,
where `ToolIntent` exists). The current Xcode cannot compile the flag.

```sh
xcodebuild -scheme Overload -configuration SiriAIPreview \
  -destination 'generic/platform=iOS' \
  -archivePath build/Overload-SiriAI.xcarchive archive
```

Upload that archive only as a **development install or internal TestFlight**. Do not send it to
external TestFlight or the App Store.

## Siri AI Developer Preview

Apple's guide is [Bringing custom actions and content to Siri](https://developer.apple.com/documentation/appintents/bringing-custom-actions-and-content-to-siri).
The API used here is the `@AppIntent(.tool)` macro, which adds `ToolIntent` conformance.
`ToolIntent` and `AppIntentTraits` are **iOS 27.3+ beta** (also iPadOS, Mac Catalyst, macOS and
visionOS 27.3+ beta). During the preview the API can change. These two intents already have a
`title` and a `description` and take no parameters, which is the metadata Siri uses to call a tool.
They return a short summary and have no app entity, so they keep the default
`IntentAuthenticationPolicy.alwaysAllowed` (the intent runs without asking for Face ID).

In a `SiriAIPreview` binary, Apple says any tool intent makes the app's **App Shortcuts unavailable
to Siri**. The shortcuts stay registered for Spotlight and the Action button. `OverloadShortcuts`
is unchanged on purpose. Debug and Release do not contain a tool intent, so Siri phrases on those
builds stay as they are today.

What Apple requires before Siri AI will call the tools, from the
[preview overview](https://developer.apple.com/documentation/appintents/siri-ai-developer-preview)
and the [3 November 2026 announcement](https://developer.apple.com/news/?id=gdk2umrf):

- A device that supports Apple Intelligence. The 8 June 2026 introduction lists iPhone 16 and later,
  iPhone 15 Pro and iPhone 15 Pro Max (and the matching iPad, Mac, Vision Pro and Watch models).
  This app's intents are on the iPhone target.
- iOS 27.3 beta, with Siri set up. Siri evaluations do not run in Simulator; they need a physical
  device. The Siri Integration Advisor is the check inside Xcode 27.3.
- The device language set to a language Siri AI supports. As of 3 November 2026 that is English,
  French, Japanese, Korean, Portuguese or Spanish. Czech is not one of them. Traditional Chinese,
  Norwegian, Turkish and Vietnamese were listed as coming later, not as available that day.
- A region where Apple Intelligence and Siri AI are available. **Siri AI is not available in the EU
  on iOS, iPadOS or watchOS.** The same announcement says Apple is still looking for a path with the
  EU, and the [8 June 2026 newsroom post](https://www.apple.com/newsroom/2026/06/due-to-dma-siri-ai-delayed-in-eu-for-ios-27-and-ipados-27/)
  says developers located in the EU cannot test or use these features for their apps on iOS, iPadOS
  or watchOS. The Czech Republic is one of the 27 member states in that post. The post also says
  Siri AI on macOS 27 and visionOS 27 is available to EU users, but Overload has neither target, so
  that does not open an on-device test of these intents.
- Not a user under 13.
- Distribution: a build signed with a development profile and run from Xcode, or **internal**
  TestFlight. External TestFlight and the App Store do not get the preview, even if the binary
  contains the API. App Store submission of custom Siri AI actions opens in the spring, per the
  3 November announcement.

From a Czech iPhone there is no end-to-end Siri AI run of this app. The check that does run on the
current SDK is Debug and Release: **Last Workout** and **This Week** stay in Shortcuts, Spotlight
and the Action button, and those configurations do not compile `@AppIntent(.tool)`.

| Target | Bundle ID | Platform |
|---|---|---|
| Overload | `cz.martinpohl.overload` | iOS 17+ |
| OverloadWatch | `cz.martinpohl.overload.watchkitapp` | watchOS 10+ |
| OverloadWidget | `cz.martinpohl.overload.widgets` | iOS 17+ |
| OverloadTests | `cz.martinpohl.overload.tests` | iOS 17+ |

Capabilities: **HealthKit** on the Watch target, plus the Watch background mode
`workout-processing`. Both are already in `project.yml`, but the HealthKit capability also has
to be enabled for the App ID in the Apple Developer portal.

## Code map

| Path | What's in it |
|---|---|
| `Shared/Models.swift` | Backup/workout/template/exercise models, matching the web app's JSON |
| `Shared/Engine.swift` | e1RM, records, stats and "last time" lookups, ported from `js/engine.js` |
| `Shared/SyncPayload.swift` | What the phone and Watch send each other |
| `iOS/OverloadStore.swift` | Local JSON store, import/merge/export, Watch context |
| `Shared/WidgetSnapshot.swift` | App Group snapshot, Monday-start week count, weekly streak, deep links |
| `iOS/WidgetBridge.swift` | Writes the snapshot after every history change and reloads WidgetKit |
| `iOSWidget/` | WidgetKit extension (small, medium, Lock Screen accessories) |
| `Tests/WidgetSnapshotTests.swift` | Snapshot serialization, streak/week count, empty state, deep links |
| `iOS/PhoneSync.swift` | iPhone side of WatchConnectivity |
| `watchOS/WatchStore.swift` | Watch state, workout in progress, sending finished workouts |
| `watchOS/WorkoutManager.swift` | HealthKit workout session and builder |
| `watchOS/SetLoggerView.swift` | Set logging with the Digital Crown, rest timer |
