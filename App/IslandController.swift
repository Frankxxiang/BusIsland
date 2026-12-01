import ActivityKit
import Foundation
import Combine

@MainActor
final class IslandController: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var status = "Not started"
    private var activity: Activity<BusActivityAttributes>?
    private var tokenTask: Task<Void, Never>?
    private var stateTask: Task<Void, Never>?
    private var pushToken: String?
    private var sessionID: String?
    private var usesRemoteUpdates = false
    private var observerAttached = false

    func attach(to store: TransitStore) {
        guard !observerAttached else { return }
        observerAttached = true
        if let existing = Activity<BusActivityAttributes>.activities.first {
            activity = existing; sessionID = existing.attributes.sessionID
            usesRemoteUpdates = existing.content.state.remoteUpdates
            isRunning = true
            status = usesRemoteUpdates ? "Reconnecting background updates" : "Updates while app is open"
            observe(existing, store: store)
        }
    }

    func start(using store: TransitStore) async {
        guard !store.pinnedTracks.isEmpty else { store.inform("Pin a saved bus first, then start the Island."); return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            store.inform("Live Activities are disabled. Enable them for Bus Island in iPhone Settings."); return
        }
        if activity != nil { await stop(using: store) }
        let id = UUID().uuidString
        let remote = store.configuration.isConfigured
        do {
            let attributes = BusActivityAttributes(sessionID: id)
            let state = store.islandContent(remote: remote)
            let created = try Activity.request(attributes: attributes,
                content: ActivityContent(state: state, staleDate: Date(timeIntervalSince1970: state.validUntil)),
                pushType: remote ? .token : nil)
            activity = created; sessionID = id; usesRemoteUpdates = remote; isRunning = true
            status = remote ? "Connecting background updates" : "Updates while app is open"
            observe(created, store: store)
        } catch {
            store.inform(remote ? "Couldn’t start push-enabled tracking. Use the Push Debug build with a paid Apple Developer account, or disconnect the server to try local tracking. \(error.localizedDescription)" : error.localizedDescription)
        }
    }

    private func observe(_ activity: Activity<BusActivityAttributes>, store: TransitStore) {
        tokenTask?.cancel(); stateTask?.cancel()
        tokenTask = Task { [weak self, weak store] in
            if !Task.isCancelled, let token = activity.pushToken, let self, let store, self.activity?.id == activity.id {
                self.pushToken = token.map { String(format: "%02x", $0) }.joined()
                await self.register(with: store)
            }
            for await token in activity.pushTokenUpdates {
                guard !Task.isCancelled, let self, let store, self.activity?.id == activity.id else { break }
                self.pushToken = token.map { String(format: "%02x", $0) }.joined()
                await self.register(with: store)
            }
        }
        stateTask = Task { [weak self, weak store] in
            for await state in activity.activityStateUpdates {
                guard !Task.isCancelled, let self else { break }
                switch state {
                case .ended, .dismissed:
                    guard self.activity?.id == activity.id else { continue }
                    let oldSession = self.sessionID
                    let remote = self.usesRemoteUpdates
                    self.isRunning = false; self.status = "Not started"
                    self.activity = nil
                    self.sessionID = nil; self.pushToken = nil; self.usesRemoteUpdates = false
                    self.tokenTask?.cancel()
                    if let store { await self.deregister(id: oldSession, remote: remote, using: store) }
                case .stale: self.status = "Arrival data needs a refresh"
                default: break
                }
            }
        }
    }

    func synchronize(with store: TransitStore) async {
        guard let activity else { return }
        guard !store.pinnedTracks.isEmpty else { await stop(using: store); return }
        let state = store.islandContent(remote: usesRemoteUpdates)
        await activity.update(ActivityContent(state: state, staleDate: Date(timeIntervalSince1970: state.validUntil)))
        if usesRemoteUpdates, pushToken != nil { await register(with: store) }
        else { status = "Updates while app is open" }
    }

    private func register(with store: TransitStore) async {
        guard usesRemoteUpdates, let pushToken, let sessionID else { return }
        struct Registration: Encodable { let id: String; let token: String; let tracks: [SavedTrack] }
        do {
            let body = try JSONEncoder().encode(Registration(id: sessionID, token: pushToken, tracks: store.pinnedTracks))
            _ = try await store.serverRequest(path: "/v1/sessions", method: "POST", body: body)
            guard self.sessionID == sessionID, isRunning else { return }
            status = "Background updates connected"
        } catch {
            if self.sessionID == sessionID && isRunning { status = "Server unreachable — refresh in app" }
        }
    }

    private func deregister(id: String?, remote: Bool, using store: TransitStore) async {
        guard remote, let id else { return }
        _ = try? await store.serverRequest(path: "/v1/sessions/\(id)", method: "DELETE")
    }

    func stop(using store: TransitStore) async {
        tokenTask?.cancel(); stateTask?.cancel()
        let current = activity
        let oldSession = sessionID
        let remote = usesRemoteUpdates
        activity = nil; pushToken = nil; sessionID = nil; usesRemoteUpdates = false
        isRunning = false; status = "Not started"
        if let current {
            let state = store.islandContent(remote: false)
            await current.end(ActivityContent(state: state, staleDate: .now), dismissalPolicy: .immediate)
        }
        await deregister(id: oldSession, remote: remote, using: store)
    }
}
