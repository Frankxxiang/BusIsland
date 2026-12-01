# Validation

## Completed on November 16, 2026

- Downloaded CAT's current static schedule and both GTFS-RT feeds successfully over HTTPS without an API key.
- Converted the schedule to a shared catalog: 12 routes, 338 stops, 999 scheduled trips, 19,815 stop times; feed version 98.
- Compiled the native Swift timetable engine and bounded Protocol Buffer decoder with Apple's Swift compiler.
- Ran 18 Swift core checks using `Tools/check_core.py`; all passed. The adapter runs the same test methods supplied for XCTest.
- Ran 20 Node.js checks, including authenticated HTTP session registration, token rotation (including an in-flight old-token rejection), persistence, deletion, and real CAT feed joins; all passed.
- Type-checked the SwiftUI app screens, store, and native map against the macOS SDK using a local ActivityKit stand-in for UI rendering. This does not validate ActivityKit itself or replace an iOS build.
- Parsed all iOS Swift source files for syntax errors.
- Validated Xcode project's OpenStep plist and both target Info.plists, push entitlements, and privacy manifest with `plutil`.
- Rendered and visually inspected the app screen previews with explicit sample data.

Core cases include zero/negative delays, absolute-time precedence, propagated delays, NO_DATA resets, skipped stops, canceled trips, service-date-specific cancellations, stale trip timestamps inside fresh feeds, stale feed fallback, holiday removals, direction filtering, times after midnight, GTFS daylight-saving behavior, malformed feeds, and signed protobuf integers.

## Remaining: requires Xcode and an iPhone / Simulator

Xcode and the iOS SDK are not installed on the development Mac. No iOS executable, IPA, device deployment, or real ActivityKit/APNs end-to-end test has been produced.

1. Build both targets in the local scheme on an iOS 17+ Simulator.
2. Search for a route by number/name and a stop by name/code; confirm unrelated stops cannot be selected.
3. Save, edit, and delete tracks; relaunch and verify persistence. Add multiple labels and confirm only two tracks can be pinned.
4. Check narrow screen sizes, larger accessibility text, VoiceOver labels, and keyboard behavior.
5. Start a Live Activity on a Dynamic Island phone. Check compact, expanded, minimal, and Lock Screen presentations with one and two tracks. Open the app from the Island and stop tracking.
6. In local mode leave the app for more than two minutes. Verify the Island displays a refresh state rather than presenting an old countdown as fresh live data.
7. Disconnect networking and verify scheduled fallback labels and stale/hidden GPS positions after two minutes.
8. With a paid account and configured server, run the Push scheme on a physical phone. Verify a token reaches the server, Apple accepts updates, and a changed CAT prediction arrives while the phone app is suspended.
9. Check token rotation, dismissal, restarting tracking, server restart, and two-hour session expiration on a device.
10. Compare a saved stop's predictions with CAT's passenger tool during active bus service. Record feed timestamps when investigating a discrepancy.

No APNs credentials were available, so the successful server tests use a fake Apple transport and real recorded CAT data. They do not claim successful delivery through Apple.
