import XCTest
@testable import TransitCore

final class TransitCoreTests: XCTestCase {
    private let now = ISO8601DateFormatter().date(from: "2026-11-16T17:00:00Z")!
    private var track: SavedTrack { SavedTrack(id: "home", routeID: "7", stopID: "b", directionID: nil, label: "Home", isPinned: true) }
    private func catalog(arrival: Int = 43_800, exceptions: [ServiceException] = [], direction: Int = 0) -> TransitCatalog {
        TransitCatalog(version: "test", generatedAt: 0, source: "test", validFrom: "20260101", validThrough: "20271231", timezone: "America/New_York",
            routes: [BusRoute(id: "7", shortName: "7", longName: "Downtown", color: "C3F5AE", stopIDs: ["a", "b"])],
            stops: [BusStop(id: "b", code: "2", name: "Library", latitude: 38, longitude: -78)],
            trips: [ScheduledTrip(id: "t", routeID: "7", serviceID: "weekday", directionID: direction, headsign: "Downtown", stops: [
                ScheduledStop(stopID: "a", sequence: 1, arrival: arrival - 300, departure: arrival - 300, headsign: "", pickupAllowed: true),
                ScheduledStop(stopID: "b", sequence: 2, arrival: arrival, departure: arrival, headsign: "", pickupAllowed: true)
            ])], services: [BusService(id: "weekday", start: "20260101", end: "20271231", weekdays: [2, 3, 4, 5, 6])], exceptions: exceptions)
    }
    private func update(stops: [StopUpdate] = [], relationship: Int = 0, startDate: String? = nil, delay: Int? = nil, timestamp: Double? = nil) -> RealtimeFeed {
        RealtimeFeed(timestamp: now.timeIntervalSince1970, trips: [TripUpdate(
            trip: TripDescriptor(tripID: "t", routeID: nil, startDate: startDate, relationship: relationship),
            timestamp: timestamp, delay: delay, stops: stops)])
    }
    private func stop(_ sequence: Int = 2, delay: Int? = nil, time: Double? = nil, relationship: Int = 0) -> StopUpdate {
        StopUpdate(sequence: sequence, stopID: nil, arrival: StopEvent(time: time, delay: delay), departure: nil, relationship: relationship)
    }
    func testScheduleIsExplicitlyNotLive() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: nil, now: now).first!
        XCTAssertFalse(next.isRealtime); XCTAssertEqual(next.minutes(at: now), 10)
    }
    func testZeroDelayStillCountsAsLive() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(delay: 0)]), now: now).first!
        XCTAssertTrue(next.isRealtime); XCTAssertEqual(next.minutes(at: now), 10)
    }
    func testNegativeDelay() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(delay: -120)]), now: now).first!
        XCTAssertEqual(next.minutes(at: now), 8)
    }
    func testAbsoluteTimeWinsOverDelay() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(delay: 500, time: now.timeIntervalSince1970 + 180)]), now: now).first!
        XCTAssertEqual(next.minutes(at: now), 3)
    }
    func testDelayPropagatesToFollowingStop() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(1, delay: 180)]), now: now).first!
        XCTAssertEqual(next.minutes(at: now), 13)
    }
    func testNoDataResetsPreviousDelay() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(1, delay: 180), stop(2, relationship: 2)]), now: now).first!
        XCTAssertFalse(next.isRealtime); XCTAssertEqual(next.minutes(at: now), 10)
    }
    func testSkippedStopIsNotShown() {
        XCTAssertTrue(ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(relationship: 1)]), now: now).isEmpty)
    }
    func testCancelledTripDoesNotBecomeScheduledArrival() {
        XCTAssertTrue(ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(relationship: 3), now: now).isEmpty)
    }
    func testCancellationForOtherServiceDateDoesNotHideToday() {
        XCTAssertEqual(ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(relationship: 3, startDate: "20261117"), now: now).count, 1)
    }
    func testOldTripTimestampCannotLookFreshInsideNewFeed() {
        let next = ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: update(stops: [stop(delay: 180)], timestamp: now.timeIntervalSince1970 - 300), now: now).first!
        XCTAssertFalse(next.isRealtime)
    }
    func testStaleFeedFallsBackToScheduled() {
        var feed = update(stops: [stop(delay: 180)]); feed.timestamp -= 121
        XCTAssertFalse(ArrivalEngine(catalog: catalog()).arrivals(for: track, feed: feed, now: now).first!.isRealtime)
    }
    func testHolidayRemoval() {
        let cat = catalog(exceptions: [ServiceException(serviceID: "weekday", date: "20261116", added: false)])
        XCTAssertTrue(ArrivalEngine(catalog: cat).arrivals(for: track, feed: nil, now: now).isEmpty)
    }
    func testDirectionFilter() {
        var other = track; other.directionID = 1
        XCTAssertTrue(ArrivalEngine(catalog: catalog()).arrivals(for: other, feed: nil, now: now).isEmpty)
    }
    func testAfterMidnightUsesPreviousServiceDay() {
        let afterMidnight = ISO8601DateFormatter().date(from: "2026-11-17T05:05:00Z")!
        let next = ArrivalEngine(catalog: catalog(arrival: 87_000)).arrivals(for: track, feed: nil, now: afterMidnight).first!
        XCTAssertEqual(next.minutes(at: afterMidnight), 5)
    }
    func testDSTBaseUsesNoonMinusTwelveHours() {
        let spring = ISO8601DateFormatter().date(from: "2026-03-08T17:00:00Z")!
        let base = ArrivalEngine(catalog: catalog()).serviceBase(spring)
        XCTAssertEqual(base, ISO8601DateFormatter().date(from: "2026-03-08T04:00:00Z")!)
    }
    func testRealCATFeedsDecode() throws {
        for name in ["trip_updates", "position_updates"] {
            let url = Bundle.module.url(forResource: name, withExtension: "pb", subdirectory: "Fixtures")!
            let feed = try GTFSRealtime.decode(Data(contentsOf: url))
            XCTAssertGreaterThan(feed.timestamp, 1_700_000_000)
            if name == "trip_updates" { XCTAssertFalse(feed.trips.isEmpty) }
            else { XCTAssertFalse(feed.vehicles.isEmpty); XCTAssertTrue(feed.vehicles.allSatisfy { (37...39).contains($0.latitude) }) }
        }
    }
    func testMalformedFeedDoesNotCrash() {
        for bytes: [UInt8] in [[], [0], [0x0a, 0xff], [0x0d], Array(repeating: 0xff, count: 12)] {
            XCTAssertThrowsError(try GTFSRealtime.decode(Data(bytes)))
        }
    }
    func testSignedProtobufDelay() throws {
        // int32 -120 represented by a ten-byte sign-extended varint.
        let message = try ProtoMessage(Data([0x08, 0x88, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01]))
        XCTAssertEqual(message.int32(1), -120)
    }
}
