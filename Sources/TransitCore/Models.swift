import Foundation

struct TransitCatalog: Codable {
    let version: String
    let generatedAt: Double
    let source: String
    let validFrom: String
    let validThrough: String
    let timezone: String
    let routes: [BusRoute]
    let stops: [BusStop]
    let trips: [ScheduledTrip]
    let services: [BusService]
    let exceptions: [ServiceException]
}

struct BusRoute: Codable, Identifiable, Hashable {
    let id: String
    let shortName: String
    let longName: String
    let color: String
    let stopIDs: [String]
    var displayName: String { shortName.isEmpty ? longName : shortName }
}

struct BusStop: Codable, Identifiable, Hashable {
    let id: String
    let code: String
    let name: String
    let latitude: Double
    let longitude: Double
}

struct ScheduledTrip: Codable {
    let id: String
    let routeID: String
    let serviceID: String
    let directionID: Int?
    let headsign: String
    let stops: [ScheduledStop]
}

struct ScheduledStop: Codable {
    let stopID: String
    let sequence: Int
    let arrival: Int?
    let departure: Int?
    let headsign: String
    let pickupAllowed: Bool
}

struct BusService: Codable {
    let id: String
    let start: String
    let end: String
    let weekdays: [Int]
}

struct ServiceException: Codable {
    let serviceID: String
    let date: String
    let added: Bool
}

struct SavedTrack: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var routeID: String
    var stopID: String
    var directionID: Int?
    var label: String
    var isPinned: Bool
}

struct RealtimeFeed {
    var timestamp: Double
    var trips: [TripUpdate] = []
    var vehicles: [VehicleLocation] = []
    func isFresh(at now: Date) -> Bool {
        let age = now.timeIntervalSince1970 - timestamp
        return age >= -60 && age <= 120
    }
}

struct TripDescriptor {
    var tripID: String
    var routeID: String?
    var startDate: String?
    var relationship: Int
}

struct TripUpdate {
    var trip: TripDescriptor
    var timestamp: Double?
    var delay: Int?
    var stops: [StopUpdate]
}

struct StopEvent {
    var time: Double?
    var delay: Int?
}

struct StopUpdate {
    var sequence: Int?
    var stopID: String?
    var arrival: StopEvent?
    var departure: StopEvent?
    var relationship: Int
}

struct VehicleLocation: Identifiable {
    let id: String
    let tripID: String
    let routeID: String?
    let latitude: Double
    let longitude: Double
    let bearing: Double?
    let timestamp: Double
}

struct BusArrival: Identifiable, Equatable {
    let id: String
    let tripID: String
    let time: Date
    let isRealtime: Bool
    let headsign: String
    let sourceTimestamp: Double?
    func minutes(at now: Date) -> Int { max(0, Int(ceil(time.timeIntervalSince(now) / 60))) }
}

enum TransitError: LocalizedError {
    case malformedFeed
    case unsupportedIncrementalFeed
    case network(String)
    var errorDescription: String? {
        switch self {
        case .malformedFeed: return "CAT returned an unreadable live feed. Try refreshing."
        case .unsupportedIncrementalFeed: return "CAT changed its feed format. Live arrivals are temporarily unavailable."
        case .network(let detail): return detail
        }
    }
}
