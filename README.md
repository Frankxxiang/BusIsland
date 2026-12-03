<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Bus Island icon" width="120" height="120">
</p>

<h1 align="center">Bus Island</h1>

<p align="center">
  Your usual bus stop. One tap away.<br>
  A personal iPhone bus tracker for Charlottesville, with arrivals on your Dynamic Island and Lock Screen.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md" lang="zh-CN">简体中文</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-142430?labelColor=0B1118&amp;color=C4F5A5" alt="Requires iOS 17 or later">
  <img src="https://img.shields.io/badge/UI-SwiftUI-C4F5A5?labelColor=142430" alt="Built with SwiftUI">
  <img src="https://img.shields.io/badge/Status-Early_testing-C4F5A5?labelColor=142430" alt="Early testing">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-C4F5A5?labelColor=142430" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="#preview">Preview</a> ·
  <a href="#features">Features</a> ·
  <a href="INSTALLATION_GUIDE.md">Installation guide</a> ·
  <a href="https://github.com/Frankxxiang/BusIsland/issues">Feedback &amp; issues</a> ·
  <a href="#license">License</a>
</p>

> [!IMPORTANT]
> **Bus Island is in early testing and is not available on the App Store.** I have not yet enrolled in the Apple Developer Program. You are welcome to explore the code, build it locally, and share feedback. The iPhone app and Live Activity extension still need to be built and tested on an iPhone or Simulator; see [validation status](VALIDATION.md).

## Preview

<p align="center">
  <img src="Preview/Overview.png" alt="Bus Island preview showing saved arrivals, the route and stop picker, and an expanded Dynamic Island tracking two buses" width="1000">
</p>

*SwiftUI screen renders on macOS using sample data. These are not screenshots of an app running on an iPhone.*

## Features

| Feature | What it does |
| --- | --- |
| Saved routes and stops | Keep your usual trips close, with Home, School, Work, or custom labels. |
| Upcoming arrivals | Check arrival estimates and filter by direction at stops serving both directions. |
| Dynamic Island & Lock Screen | Follow up to two saved buses in one Live Activity. |
| Map view | See fresh bus positions and saved stops on a map. |
| Clear arrival status | Distinguish live predictions, scheduled arrivals, and information that needs refreshing. |
| Optional background updates | Connect a private server for fresh Live Activity updates while the app is in the background. |

## Try it locally

Bus Island requires **iOS 17 or later**. The Dynamic Island presentation needs an iPhone with Dynamic Island; other supported iPhones can show the Lock Screen Live Activity.

1. Install Xcode and its iOS platform components, then open `BusIsland.xcodeproj`.
2. Set your own bundle identifier prefix and select your signing team for both app targets.
3. Choose your iPhone as the run destination and build the app.

Follow the [Installation Guide](INSTALLATION_GUIDE.md) for the full setup, signing instructions, and optional background-update server. This repository is a source project, not a signed, installable IPA.

## Why I built this

I started this project because the bus systems around my school and Charlottesville have some shortcomings in how they present information to riders. Finding the right route, stop, and arrival time can take more effort than it should, especially for everyday trips.

Bus Island is my attempt to make that experience easier. It presents the same underlying public transit information through a more modern iPhone UI, keeping the routes and stops you use most close at hand. The current version uses CAT's public transit feeds.

## Data and privacy

Bus Island is an independent personal project. It uses [CAT's public transit data](https://www.charlottesville.gov/1843/GTFS-Data-for-Developers) and is not an official CAT or ETA app. Arrival times are estimates.

There is no analytics, advertising, account signup, or request for your GPS location. The optional background-update server stores the route, stop, label, and session tokens needed to deliver updates; setup and storage details are in the [Installation Guide](INSTALLATION_GUIDE.md).

## Feedback and development

Found a problem or have an idea? [Open an issue](https://github.com/Frankxxiang/BusIsland/issues) with what you expected and what happened. Feedback from local testing is welcome.

For background updates, timetable maintenance, and development checks, see the [Installation Guide](INSTALLATION_GUIDE.md). Completed checks and the remaining iPhone test checklist are in [VALIDATION.md](VALIDATION.md).

## License

Bus Island's original code and documentation are licensed under the [MIT License](LICENSE). You may use, modify, and distribute them, including commercially and in closed-source projects, provided you retain the copyright and license notices. The software is provided without warranty.

CAT/ETA transit feeds and derived data, including the [bundled catalog](Resources/catalog.json) and [recorded test feeds](Tests/TransitCoreTests/Fixtures/), are third-party materials and are not covered by this MIT license. Their use and redistribution are subject to applicable upstream terms; see [Data sources](INSTALLATION_GUIDE.md#data-sources).
