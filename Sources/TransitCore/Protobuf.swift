import Foundation

// A bounded decoder for the official GTFS-RT fields we consume. Unknown fields
// are skipped, so agency extensions don't prevent reading standard data.
struct ProtoMessage {
    enum Value {
        case integer(UInt64), bytes(Data), fixed32(UInt32), fixed64(UInt64)
    }
    var fields: [Int: [Value]] = [:]

    init(_ data: Data) throws {
        let bytes = [UInt8](data)
        var offset = 0
        func varint() throws -> UInt64 {
            var value: UInt64 = 0
            for shift in stride(from: 0, through: 63, by: 7) {
                guard offset < bytes.count else { throw TransitError.malformedFeed }
                let byte = bytes[offset]; offset += 1
                if shift == 63 && byte > 1 { throw TransitError.malformedFeed }
                value |= UInt64(byte & 0x7f) << shift
                if byte & 0x80 == 0 { return value }
            }
            throw TransitError.malformedFeed
        }
        while offset < bytes.count {
            let key = try varint()
            guard key >> 3 > 0, key >> 3 <= 536_870_911 else { throw TransitError.malformedFeed }
            let value: Value
            switch key & 7 {
            case 0: value = .integer(try varint())
            case 2:
                let length = try varint()
                guard length <= UInt64(bytes.count - offset) else { throw TransitError.malformedFeed }
                value = .bytes(Data(bytes[offset ..< offset + Int(length)])); offset += Int(length)
            case 5:
                guard offset + 4 <= bytes.count else { throw TransitError.malformedFeed }
                let n = (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[offset + $1]) << ($1 * 8) }
                value = .fixed32(n); offset += 4
            case 1:
                guard offset + 8 <= bytes.count else { throw TransitError.malformedFeed }
                let n = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[offset + $1]) << ($1 * 8) }
                value = .fixed64(n); offset += 8
            default: throw TransitError.malformedFeed
            }
            fields[Int(key >> 3), default: []].append(value)
        }
    }

    func uint(_ n: Int) -> UInt64? {
        guard case .integer(let x) = fields[n]?.last else { return nil }; return x
    }
    func int32(_ n: Int) -> Int? { uint(n).map { Int(Int32(truncatingIfNeeded: $0)) } }
    func data(_ n: Int) -> Data? {
        guard case .bytes(let x) = fields[n]?.last else { return nil }; return x
    }
    func string(_ n: Int) -> String? { data(n).flatMap { String(data: $0, encoding: .utf8) } }
    func float(_ n: Int) -> Double? {
        guard case .fixed32(let x) = fields[n]?.last else { return nil }; return Double(Float(bitPattern: x))
    }
    func message(_ n: Int) throws -> ProtoMessage? { try data(n).map(ProtoMessage.init) }
    func messages(_ n: Int) throws -> [ProtoMessage] {
        try (fields[n] ?? []).compactMap { v in
            guard case .bytes(let d) = v else { return nil }; return try ProtoMessage(d)
        }
    }
}

enum GTFSRealtime {
    static func decode(_ data: Data) throws -> RealtimeFeed {
        let root = try ProtoMessage(data)
        guard let header = try root.message(1), let time = header.uint(3),
              let version = header.string(1), ["1.0", "2.0"].contains(version) else {
            throw TransitError.malformedFeed
        }
        guard header.uint(2) ?? 0 == 0 else { throw TransitError.unsupportedIncrementalFeed }
        var feed = RealtimeFeed(timestamp: Double(time))
        for entity in try root.messages(2) where entity.uint(2) != 1 {
            if let update = try entity.message(3), let descriptor = try update.message(1) {
                let stops = try update.messages(2).map { s in
                    StopUpdate(sequence: s.uint(1).map(Int.init), stopID: s.string(4),
                               arrival: try s.message(2).map(event), departure: try s.message(3).map(event),
                               relationship: Int(s.uint(5) ?? 0))
                }
                feed.trips.append(TripUpdate(trip: trip(descriptor), timestamp: update.uint(4).map(Double.init),
                                             delay: update.int32(5), stops: stops))
            }
            if let vehicle = try entity.message(4), let position = try vehicle.message(2),
               let lat = position.float(1), let lon = position.float(2),
               lat.isFinite, lon.isFinite, abs(lat) <= 90, abs(lon) <= 180 {
                let descriptor = try vehicle.message(1)
                let details = try vehicle.message(8)
                feed.vehicles.append(VehicleLocation(id: details?.string(1) ?? entity.string(1) ?? UUID().uuidString,
                    tripID: descriptor?.string(1) ?? "", routeID: descriptor?.string(5),
                    latitude: lat, longitude: lon, bearing: position.float(3),
                    timestamp: vehicle.uint(5).map(Double.init) ?? feed.timestamp))
            }
        }
        return feed
    }

    private static func trip(_ p: ProtoMessage) -> TripDescriptor {
        TripDescriptor(tripID: p.string(1) ?? "", routeID: p.string(5), startDate: p.string(3), relationship: Int(p.uint(4) ?? 0))
    }
    private static func event(_ p: ProtoMessage) -> StopEvent {
        StopEvent(time: p.uint(2).map(Double.init), delay: p.int32(1))
    }
}
