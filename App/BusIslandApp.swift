import SwiftUI

@main
struct BusIslandApp: App {
    @StateObject private var store = TransitStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    await store.foregroundLoop()
                }
        }
    }
}
