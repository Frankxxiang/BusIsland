import Foundation

struct ArrivalEngine {
    let catalog: TransitCatalog
    let tripsByID: [String: ScheduledTrip]
    let routesByID: [String: BusRoute]
    let stopsByID: [String: BusStop]
    private let tripsByRoute: [String: [ScheduledTrip]]
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: catalog.timezone) ?? TimeZone(secondsFromGMT: -18000)!
        return c
    }

    init(catalog: TransitCatalog) {
        self.catalog = catalog
        tripsByID = Dictionary(uniqueKeysWithValues: catalog.trips.map { ($0.id, $0) })
        routesByID = Dictionary(uniqueKeysWithValues: catalog.routes.map { ($0.id, $0) })
        stopsByID = Dictionary(uniqueKeysWithValues: catalog.stops.map { ($0.id, $0) })
        tripsByRoute = Dictionary(grouping: catalog.trips, by: \.routeID)
    }

    func dayKey(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year!, c.month!, c.day!)
    }

    func isActive(_ serviceID: String, on date: Date) -> Bool {
        let key = dayKey(date)
        if let exception = catalog.exceptions.last(where: { $0.serviceID == serviceID && $0.date == key }) {
            return exception.added
        }
        return catalog.services.contains {
            $0.id == serviceID && $0.start <= key && $0.end >= key && $0.weekdays.contains(calendar.component(.weekday, from: date))
        }
    }

    // GTFS measures times from local noon minus 12 hours, including DST days.
    func serviceBase(_ date: Date) -> Date {
        calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)!.addingTimeInterval(-43_200)
    }

    func directions(routeID: String, stopID: String) -> [(id: Int, name: String)] {
        var found: [Int: String] = [:]
        for trip in tripsByRoute[routeID] ?? [] {
            guard let direction = trip.directionID, let stop = trip.stops.first(where: { $0.stopID == stopID && $0.pickupAllowed }) else { continue }
            let name = stop.headsign.isEmpty ? trip.headsign : stop.headsign
            if found[direction] == nil { found[direction] = name.isEmpty ? "Direction \(direction + 1)" : name }
        }
        return found.sorted(by: { $0.key < $1.key }).map { ($0.key, $0.value) }
    }

    func arrivals(for track: SavedTrack, feed: RealtimeFeed?, now: Date = Date(), limit: Int = 3) -> [BusArrival] {
        let usable = feed?.isFresh(at: now) == true ? feed : nil
        let updates = Dictionary(grouping: usable?.trips ?? [], by: { $0.trip.tripID })
        var results: [BusArrival] = []
        // Yesterday includes GTFS times >= 24:00; tomorrow includes next-day service.
        for offset in -1...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let key = dayKey(day)
            let base = serviceBase(day)
            for trip in tripsByRoute[track.routeID] ?? [] where isActive(trip.serviceID, on: day) {
                if let direction = track.directionID, direction != trip.directionID { continue }
                let update = updates[trip.id]?.first { u in
                    let timestamp = u.timestamp ?? usable!.timestamp
                    let age = now.timeIntervalSince1970 - timestamp
                    return (u.trip.startDate == nil || u.trip.startDate == key) && age >= -60 && age <= 120
                }
                if let relationship = update?.trip.relationship, [3, 7].contains(relationship) { continue }
                for stop in trip.stops where stop.stopID == track.stopID && stop.pickupAllowed {
                    guard let seconds = stop.arrival ?? stop.departure else { continue }
                    let scheduled = base.addingTimeInterval(Double(seconds))
                    let prediction = estimate(stop: stop, trip: trip, update: update, base: base, scheduled: scheduled)
                    if prediction.skipped { continue }
                    let time = prediction.time ?? scheduled
                    guard time >= now.addingTimeInterval(-30), time <= now.addingTimeInterval(43_200) else { continue }
                    results.append(BusArrival(id: "\(trip.id):\(key):\(stop.sequence)", tripID: trip.id, time: time,
                        isRealtime: prediction.time != nil,
                        headsign: stop.headsign.isEmpty ? trip.headsign : stop.headsign,
                        sourceTimestamp: prediction.time != nil ? update?.timestamp ?? usable?.timestamp : nil))
                }
            }
        }
        // Absolute-time updates for new/unscheduled trips not present in the catalog.
        for update in usable?.trips ?? [] where tripsByID[update.trip.tripID] == nil && update.trip.routeID == track.routeID {
            guard track.directionID == nil, ![3, 7].contains(update.trip.relationship) else { continue }
            let timestamp = update.timestamp ?? usable!.timestamp
            guard now.timeIntervalSince1970 - timestamp <= 120, timestamp <= now.timeIntervalSince1970 + 60 else { continue }
            for stop in update.stops where stop.stopID == track.stopID && stop.relationship == 0 {
                guard let epoch = stop.arrival?.time ?? stop.departure?.time,
                      epoch >= now.timeIntervalSince1970 - 30, epoch <= now.timeIntervalSince1970 + 43_200 else { continue }
                results.append(BusArrival(id: "added:\(update.trip.tripID):\(epoch)", tripID: update.trip.tripID,
                    time: Date(timeIntervalSince1970: epoch), isRealtime: true, headsign: "Additional service", sourceTimestamp: timestamp))
            }
        }
        return Array(results.sorted { $0.time < $1.time }.prefix(limit))
    }

    private func estimate(stop: ScheduledStop, trip: ScheduledTrip, update: TripUpdate?, base: Date, scheduled: Date) -> (time: Date?, skipped: Bool) {
        guard let update else { return (nil, false) }
        var delay = update.delay
        var absolute: Date?
        let ordered = update.stops.sorted {
            sequence($0, in: trip) < sequence($1, in: trip)
        }
        for change in ordered {
            let seq = sequence(change, in: trip)
            guard seq <= stop.sequence else { break }
            let exact = seq == stop.sequence
            if change.relationship == 1 {
                if exact { return (nil, true) }
                continue // SKIPPED does not erase the preceding delay.
            }
            if change.relationship == 2 { delay = nil; absolute = nil; continue }
            let event = change.arrival ?? change.departure
            if let time = event?.time {
                if exact { absolute = Date(timeIntervalSince1970: time) }
                if let reference = trip.stops.first(where: { $0.sequence == seq }), let sec = reference.arrival ?? reference.departure {
                    delay = Int(time - base.timeIntervalSince1970 - Double(sec))
                }
            } else if let newDelay = event?.delay { delay = newDelay }
        }
        return (absolute ?? delay.map { scheduled.addingTimeInterval(Double($0)) }, false)
    }

    private func sequence(_ update: StopUpdate, in trip: ScheduledTrip) -> Int {
        update.sequence ?? trip.stops.first(where: { $0.stopID == update.stopID })?.sequence ?? Int.max
    }
}
