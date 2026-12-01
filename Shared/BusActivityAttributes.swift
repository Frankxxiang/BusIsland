import Foundation
import ActivityKit

struct IslandEntry: Codable, Hashable, Identifiable {
    let id: String
    let label: String
    let routeName: String
    let stopName: String
    let arrivalEpoch: Double?
    let isRealtime: Bool
}

struct BusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let entries: [IslandEntry]
        let updatedAt: Double
        let validUntil: Double
        let remoteUpdates: Bool
    }
    let sessionID: String
}
