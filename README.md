# Bus Island

A personal iPhone bus tracker for Charlottesville Area Transit, based on your wireframe. Save a bus line and stop once, then check its next arrivals immediately. Pin two saved buses to a single Dynamic Island / Lock Screen Live Activity.

[View the screen overview](Preview/Overview.png) (sample data).

## What's included

- Home screen with saved route/stop cards and next-arrival estimates.
- Searchable bus line and stop lists; stops are restricted to the selected line.
- Direction filtering when a stop serves both directions.
- Home, School, Work, and custom labels; edit, delete, and pin controls.
- One- and two-bus Dynamic Island layouts, an expanded presentation, and a Lock Screen card.
- A map of fresh bus GPS positions and your saved stops.
- CAT's public live feeds, with a bundled timetable containing 12 routes and 338 stops.
- An optional private server for fresh Live Activity predictions after the app is suspended.
- An Xcode project with no third-party iOS dependencies, and local/server tests.

**Build status:** The data engine and server are tested. The SwiftUI app views have been type-checked and rendered using the Mac SDK. The actual iPhone app and ActivityKit extension have **not** been built or run on an iPhone or Simulator: this Mac does not have Xcode / the iOS SDK installed. This is a source project, not a signed, installable IPA.

## Install on your own iPhone

You do not need an App Store release.

1. Install **Xcode** from Apple and open it once to install the iOS platform components.
2. Open **BusIsland.xcodeproj**.
3. Select the project, then **Build Settings**. Change the project-level `BUNDLE_IDENTIFIER_PREFIX` from `com.example` to a unique reverse-domain prefix of your choosing (for example `com.yourname`). Both targets derive their identifiers from it.
4. In **Signing & Capabilities**, select your Apple account's team for **both** `BusIsland` and `BusIslandLiveActivity`. Leave automatic signing enabled.
5. Connect your iPhone to your Mac, trust it, and enable Developer Mode on the phone if Xcode requests it.
6. Choose the **BusIsland** scheme and your iPhone as the run destination. Press Run.
7. Tap **Add tracking**, choose a line and stop, choose a direction if needed, select a label, and save. Your first two saved buses are pinned automatically.
8. Tap **Start Island**, then leave the app to see the Dynamic Island. Long-press the Island to expand it. Tap it to return to the app.

Requires iOS 17 or later. An iPhone with Dynamic Island is needed for the Island presentation. Other supported iPhones can show the Lock Screen Live Activity.

With a free Apple account, personal development installation expires after seven days and needs rebuilding/reinstallation. Apple Developer Program membership is not required to try local tracking, but is required for the Apple push capability used by background updates.

## Two update modes

| Mode | While app is open | After leaving the app |
| --- | --- | --- |
| Local, no server | Fetches CAT's feeds every 30 seconds | Counts down the last prediction. Marks it stale after at most two minutes. Open the app to refresh. |
| Connected private server | Same immediate arrival display | Server checks CAT every 30 seconds and attempts an Apple Live Activity update at most once a minute. iOS controls delivery; exact timing isn't guaranteed. |

An on-screen countdown changing is not evidence of a fresh prediction. The app labels **Live prediction**, **Scheduled**, and **Needs refresh** separately. Scheduled times are not presented as real-time ETAs. Old vehicle positions are hidden.

The connected server ends a tracking session after two hours. Start another session when needed. Apple also imposes its own Live Activity lifetime limits.

## Enable fresh background updates

The server is included but has not been deployed, and no Apple credentials have been created or used.

1. Enroll in the Apple Developer Program if you want push updates. Apple currently lists membership at US$99/year, with regional pricing.
2. Register your app's bundle identifier and enable Push Notifications in your Apple developer account. In Xcode choose **BusIsland Push**, the included `Push Debug` scheme. That configuration includes the development push entitlement. Ensure automatic signing creates a profile with the push capability.
3. Create an Apple APNs signing key and keep its `.p8` file outside this project. Note its Key ID and your Team ID. Never put this private key in the phone app or commit it.
4. In `Server`, copy `.env.example` to `.env`. Fill in the key path, IDs, and actual app bundle identifier. Generate a random access token with `openssl rand -hex 32` and set `BUS_ISLAND_ACCESS_TOKEN` to it.
5. Use Node.js 22.9 or newer. From `Server`, run `npm start`. There are no packages to install.
6. Put the service behind an HTTPS endpoint you control. It binds to `127.0.0.1:8787` by default. A phone needs a reachable HTTPS address; its `localhost` is the phone itself. Keep the service running and its host awake during tracking.
7. In the app's Settings, enter the HTTPS address and the **server access token**, then Save connection. Start the Island again. Its status should change to **Background updates connected**.

Use `APNS_ENVIRONMENT=sandbox` for the included development build. A distribution-signed build requires production push credentials/environment and an appropriate distribution entitlement/profile. The included Release configuration is intentionally local-only until you configure that distribution setup.

The server stores active session tokens and your chosen route/stop/label in `Server/.state`, with restricted filesystem permissions. The phone stores the server access token in its Keychain. All server endpoints require the token. There is no analytics, advertising, account signup, or request for your GPS location.

If a session says connected but stops changing, check the server's authenticated `/v1/health` response for `pushErrors`, check the server logs, and confirm the bundle ID and sandbox/production environment. Apple push credentials and a physical device are needed to validate actual APNs delivery.

## Timetable maintenance

The bundled catalog was imported on November 16, 2026 from CAT / ETA's public feed, version 98, advertised as valid through October 23, 2027. Route or schedule changes can happen earlier.

Update it before a new build, and periodically on a running server:

```sh
python3 Tools/import_gtfs.py
```

To use a local ZIP instead:

```sh
python3 Tools/import_gtfs.py --zip /path/to/gtfs.zip
```

The server reloads the catalog within five minutes. Connected apps check for an updated catalog once per day while in the foreground. Local-only apps use the bundled timetable until rebuilt. If CAT introduces unknown trip IDs, delay-only predictions for those trips cannot be resolved until the catalog is updated; the app falls back to clearly labeled scheduled information rather than inventing an ETA.

## Data sources

- [CAT developer page](https://www.charlottesville.gov/1843/GTFS-Data-for-Developers)
- [Static timetable](https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/gtfs.zip)
- [Trip updates](https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/trip_updates.pb)
- [Vehicle positions](https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/position_updates.pb)

The feeds were successfully fetched without authentication during development. This does not establish a redistribution license, guaranteed availability, or an agreed request limit. Confirm CAT's current terms before publishing or distributing the app. This personal prototype polls at a modest fixed interval and the server does not poll CAT with no active tracking sessions.

## Development and checks

```sh
# Standard core tests on a Mac with Xcode:
swift test

# Same core checks when only Apple's command-line tools are installed:
python3 Tools/check_core.py

# Server unit and HTTP integration checks:
cd Server
npm test
```

To regenerate the checked-in Xcode project after changing the source file list:

```sh
python3 Tools/generate_project.py
```

Example Simulator build once Xcode is installed:

```sh
xcodebuild -project BusIsland.xcodeproj -scheme BusIsland \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/BusIslandDerivedData CODE_SIGNING_ALLOWED=NO build
```

`--demo` is a Debug-only launch argument for screenshots. It uses explicitly marked sample arrivals, never writes sample favorites to storage, and makes no CAT requests. Normal launches begin with an empty list and show only real or scheduled data.

See `VALIDATION.md` for completed checks and the remaining iPhone test checklist. Preview images use sample data and are renders of the shared SwiftUI screens on macOS, not screenshots of an installed iPhone app.

## Platform references

- [Apple: personal development installation](https://developer.apple.com/help/account/basics/about-your-developer-account)
- [Apple: membership pricing](https://developer.apple.com/help/account/membership/program-enrollment)
- [Apple: Live Activities and constraints](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- [Apple: Live Activity push updates](https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications)
- [GTFS Realtime reference](https://gtfs.org/documentation/realtime/reference/)
