# Bus Island

A personal iPhone bus tracker that presents Charlottesville Area Transit (CAT) information in a cleaner, more modern interface, with arrival updates on the Dynamic Island and Lock Screen.

## Testing status

Bus Island is currently in an early testing stage. I have not yet enrolled in the Apple Developer Program, so the app is **not available on the App Store**.

Everyone is welcome to explore the code, build the app locally, try it out, and share feedback or report issues. Once I enroll in the Apple Developer Program and publish the app on the App Store, anyone will be able to download it and give it a try. In the meantime, local setup instructions are in the [Installation Guide](INSTALLATION_GUIDE.md).

## Why I built this

I started this project because the bus systems around my school and Charlottesville have some shortcomings in how they present information to riders. Finding the right route, stop, and arrival time can take more effort than it should, especially for everyday trips.

Bus Island is my attempt to make that experience easier. It presents the same underlying public transit information through a more modern iPhone UI, keeping the routes and stops you use most close at hand. The current version uses CAT's public transit feeds.

## What it does

- Save frequently used routes and stops, with Home, School, Work, or custom labels.
- Check upcoming arrivals and filter by direction when a stop serves both directions.
- Follow up to two saved buses in one Dynamic Island or Lock Screen Live Activity.
- See fresh bus positions and saved stops on a map.
- Distinguish live predictions, scheduled arrivals, and information that needs refreshing.
- Optionally connect a private server for fresh Live Activity updates while the app is in the background.

[View the screen overview](Preview/Overview.png). The preview uses sample data.

## Data and privacy

Bus Island is an independent personal project. It uses [CAT's public transit data](https://www.charlottesville.gov/1843/GTFS-Data-for-Developers) and is not an official CAT or ETA app. Arrival times are estimates.

There is no analytics, advertising, account signup, or request for your GPS location. The optional background-update server stores the route, stop, label, and session tokens needed to deliver updates; setup and storage details are in the [Installation Guide](INSTALLATION_GUIDE.md).

For installation, background updates, timetable maintenance, and development checks, see the [Installation Guide](INSTALLATION_GUIDE.md).
