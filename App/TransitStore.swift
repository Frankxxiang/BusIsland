import Foundation
import SwiftUI
import Security

struct ServerConfiguration {
    var url: String
    var accessToken: String
    var isConfigured: Bool { URL(string: url)?.scheme == "https" && !accessToken.isEmpty }
}

enum SecureToken {
    static let service = "BusIsland.BackgroundServer"
    static func read() -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: "access-token",
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    static func write(_ token: String) throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: "access-token"]
        guard !token.isEmpty else { SecItemDelete(query as CFDictionary); return }
        let update = [kSecValueData as String: Data(token.utf8)]
        let existing = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if existing == errSecSuccess { return }
        guard existing == errSecItemNotFound else {
            throw TransitError.network("Couldn’t securely update the server access token.")
        }
        var item = query
        item[kSecValueData as String] = Data(token.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
            throw TransitError.network("Couldn’t securely save the server access token.")
        }
    }
}

@MainActor
final class TransitStore: ObservableObject {
    @Published private(set) var engine: ArrivalEngine?
    @Published private(set) var tracks: [SavedTrack] = []
    @Published private(set) var arrivals: [String: [BusArrival]] = [:]
    @Published private(set) var vehicles: [VehicleLocation] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var feedTimestamp: Double?
    @Published var message: String?
    @Published var showMessage = false
    @Published var selectedTab = 0
    @Published var configuration: ServerConfiguration
    @Published private(set) var networkNotice: String?
    @Published var isDemo = false
    let island = IslandController()
    private var tripFeed: RealtimeFeed?
    private var positionFeed: RealtimeFeed?
    private var session: URLSession
    private var catalogCheckedAt: Date?

    init() {
        configuration = ServerConfiguration(url: UserDefaults.standard.string(forKey: "serverURL") ?? "", accessToken: SecureToken.read())
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
        if let saved = UserDefaults.standard.data(forKey: "savedTracks.v1"),
           let decoded = try? JSONDecoder().decode([SavedTrack].self, from: saved) { tracks = decoded }
        do {
            let bundledURL = Bundle.main.url(forResource: "catalog", withExtension: "json")
            let cacheURL = Self.catalogCacheURL
            let bundled = try bundledURL.map { try JSONDecoder().decode(TransitCatalog.self, from: Data(contentsOf: $0)) }
            let cached = try? JSONDecoder().decode(TransitCatalog.self, from: Data(contentsOf: cacheURL))
            if let best = [bundled, cached].compactMap({ $0 }).max(by: { $0.generatedAt < $1.generatedAt }) {
                engine = ArrivalEngine(catalog: best)
            } else { throw TransitError.network("The stop catalog is missing. Rebuild the app with Resources/catalog.json.") }
        } catch { networkNotice = error.localizedDescription }
        // A launch argument supplies an explicit, isolated UI demonstration.
        // Normal launches never create fake favorites, bus locations, or ETAs.
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--demo") { loadDemo() }
        #endif
        recalculate()
    }

    private static var catalogCacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("bus-island-catalog.json")
    }
    var pinnedTracks: [SavedTrack] { Array(tracks.filter(\.isPinned).prefix(2)) }
    var hasFreshData: Bool { tripFeed?.isFresh(at: Date()) == true }
    var catalogExpired: Bool { engine.map { $0.dayKey(Date()) > $0.catalog.validThrough } ?? true }

    func foregroundLoop() async {
        island.attach(to: self)
        while !Task.isCancelled {
            await refresh()
            do { try await Task.sleep(nanoseconds: 30_000_000_000) } catch { break }
        }
    }

    func refresh() async {
        guard !isRefreshing, !isDemo else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        recalculate() // Expire cached predictions/positions immediately on returning to the app.
        async let trips = fetchFeed("trip_updates.pb")
        async let positions = fetchFeed("position_updates.pb")
        let (tripResult, positionResult) = await (trips, positions)
        switch tripResult {
        case .success(let feed):
            tripFeed = feed; feedTimestamp = feed.timestamp; lastSuccess = Date()
            networkNotice = feed.isFresh(at: Date()) ? nil : "CAT’s live feed is older than two minutes. Showing scheduled times."
        case .failure:
            networkNotice = "Couldn’t reach CAT. Live predictions expire after two minutes; scheduled times remain available."
        }
        if case .success(let feed) = positionResult { positionFeed = feed }
        recalculate()
        await island.synchronize(with: self)
        if configuration.isConfigured, catalogCheckedAt == nil || Date().timeIntervalSince(catalogCheckedAt!) > 86_400 {
            await refreshCatalog()
        }
    }

    private func fetchFeed(_ filename: String) async -> Result<RealtimeFeed, Error> {
        do {
            let url = URL(string: "https://s3.amazonaws.com/etatransit.gtfs/catpublic.etaspot.net/\(filename)")!
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 10_000_000 else { throw TransitError.malformedFeed }
            return .success(try GTFSRealtime.decode(data))
        } catch { return .failure(error) }
    }

    func recalculate() {
        guard let engine, !isDemo else { return }
        arrivals = Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, engine.arrivals(for: $0, feed: tripFeed)) })
        vehicles = (positionFeed?.isFresh(at: Date()) == true ? positionFeed?.vehicles : nil)?.filter {
            Date().timeIntervalSince1970 - $0.timestamp <= 120 && $0.timestamp <= Date().timeIntervalSince1970 + 60
        } ?? []
    }

    func save(_ track: SavedTrack) {
        if let index = tracks.firstIndex(where: { $0.id == track.id }) { tracks[index] = track }
        else { tracks.append(track) }
        if tracks.filter(\.isPinned).count > 2 {
            var count = 0
            for i in tracks.indices where tracks[i].isPinned { count += 1; if count > 2 { tracks[i].isPinned = false } }
        }
        persist()
    }

    func remove(_ id: String) { tracks.removeAll { $0.id == id }; persist() }
    func togglePin(_ id: String) {
        guard let index = tracks.firstIndex(where: { $0.id == id }) else { return }
        if !tracks[index].isPinned && pinnedTracks.count >= 2 {
            inform("The Island has room for two buses. Unpin one before adding another."); return
        }
        tracks[index].isPinned.toggle(); persist()
    }
    private func persist() {
        guard !isDemo else { recalculate(); return }
        UserDefaults.standard.set(try? JSONEncoder().encode(tracks), forKey: "savedTracks.v1")
        recalculate()
        Task { await island.synchronize(with: self) }
    }
    func inform(_ text: String) { message = text; showMessage = true }

    func entry(for track: SavedTrack) -> IslandEntry {
        let next = arrivals[track.id]?.first
        return IslandEntry(id: track.id, label: track.label,
            routeName: engine?.routesByID[track.routeID]?.displayName ?? track.routeID,
            stopName: engine?.stopsByID[track.stopID]?.name ?? "Stop \(track.stopID)",
            arrivalEpoch: next?.time.timeIntervalSince1970, isRealtime: next?.isRealtime ?? false)
    }
    func islandContent(remote: Bool) -> BusActivityAttributes.ContentState {
        let now = Date().timeIntervalSince1970
        let timestamps = pinnedTracks.compactMap { arrivals[$0.id]?.first?.sourceTimestamp }
        let validUntil = min(now + 120, timestamps.min().map { $0 + 120 } ?? now + 120)
        return .init(entries: pinnedTracks.map(entry), updatedAt: now, validUntil: validUntil, remoteUpdates: remote)
    }

    func serverRequest(path: String, method: String = "GET", body: Data? = nil, using config: ServerConfiguration? = nil) async throws -> Data {
        let config = config ?? configuration
        guard config.isConfigured, let base = URL(string: config.url), base.user == nil, base.password == nil,
              base.query == nil, base.fragment == nil,
              let url = URL(string: config.url.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + path) else {
            throw TransitError.network("Enter an HTTPS server address and its access token.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method; request.httpBody = body
        request.setValue("Bearer \(config.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
            throw TransitError.network("The background server didn’t accept the request. Check its address, token, and configuration.")
        }
        return data
    }

    func saveServer(_ config: ServerConfiguration) async throws -> Bool {
        if config.url.isEmpty && config.accessToken.isEmpty {
            await island.stop(using: self)
            try SecureToken.write(""); configuration = config
            UserDefaults.standard.removeObject(forKey: "serverURL")
            return false
        }
        let data = try await serverRequest(path: "/v1/health", using: config)
        struct Health: Decodable { let pushEnabled: Bool }
        let health = try JSONDecoder().decode(Health.self, from: data)
        await island.stop(using: self) // Deregister from the previous server before changing credentials.
        try SecureToken.write(config.accessToken)
        configuration = config
        UserDefaults.standard.set(config.url, forKey: "serverURL")
        catalogCheckedAt = nil
        await refreshCatalog()
        return health.pushEnabled
    }

    private func refreshCatalog() async {
        do {
            let data = try await serverRequest(path: "/v1/catalog")
            guard data.count < 20_000_000 else { return }
            let catalog = try JSONDecoder().decode(TransitCatalog.self, from: data)
            guard !catalog.routes.isEmpty, !catalog.stops.isEmpty,
                  Set(catalog.routes.map(\.id)).count == catalog.routes.count,
                  Set(catalog.stops.map(\.id)).count == catalog.stops.count,
                  Set(catalog.trips.map(\.id)).count == catalog.trips.count else { return }
            try data.write(to: Self.catalogCacheURL, options: .atomic)
            engine = ArrivalEngine(catalog: catalog); catalogCheckedAt = Date(); recalculate()
        } catch { /* Bundled schedule remains available; failed refresh retries next foreground poll. */ }
    }

    #if DEBUG
    func loadDemo() {
        isDemo = true
        guard let engine, let route = engine.catalog.routes.first(where: { $0.shortName == "7" }),
              let first = route.stopIDs.first, let second = route.stopIDs.dropFirst().first else { return }
        tracks = [SavedTrack(routeID: route.id, stopID: first, label: "Home", isPinned: true),
                  SavedTrack(routeID: route.id, stopID: second, label: "School", isPinned: true)]
        networkNotice = "Preview only — sample arrival times."
        arrivals = Dictionary(uniqueKeysWithValues: tracks.enumerated().map { i, track in
            (track.id, [BusArrival(id: "demo-\(i)", tripID: "demo", time: Date().addingTimeInterval(Double(i == 0 ? 360 : 1020)),
                                 isRealtime: true, headsign: "Downtown", sourceTimestamp: Date().timeIntervalSince1970)])
        })
    }
    #endif
}
