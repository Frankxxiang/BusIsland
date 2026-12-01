import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: TransitStore
    @Environment(\.dismiss) private var dismiss
    @State private var serverURL = ""
    @State private var token = ""
    @State private var saving = false
    @State private var result: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                HStack {
                    Text("Make it yours.").font(.system(size: 30, weight: .bold, design: .rounded))
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").padding(12).background(IslandTheme.surface, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Close settings")
                }
                VStack(alignment: .leading, spacing: 12) {
                    Label("Background arrivals", systemImage: "antenna.radiowaves.left.and.right").font(.headline)
                    Text("The app refreshes every 30 seconds while open. A Live Activity keeps counting down when you leave, but new predictions need a connected background server.")
                        .font(.system(size: 14)).foregroundStyle(IslandTheme.secondary)
                    Text("Without a server, the Island marks its data as stale after two minutes. Open the app to refresh it.")
                        .font(.system(size: 13)).foregroundStyle(IslandTheme.secondary)
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text("OPTIONAL SERVER").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(IslandTheme.secondary)
                    TextField("https://your-server.example", text: $serverURL).autocorrectionDisabled()
                        .font(.system(size: 14)).padding(15).background(IslandTheme.raised, in: RoundedRectangle(cornerRadius: 13))
                    SecureField("Server access token", text: $token).font(.system(size: 14)).padding(15).background(IslandTheme.raised, in: RoundedRectangle(cornerRadius: 13))
                    Text("Use the server included with this project. Apple signing keys stay on your server; never paste them here.")
                        .font(.system(size: 11)).foregroundStyle(IslandTheme.secondary)
                    PrimaryButton(title: saving ? "Checking connection…" : "Save connection", icon: "checkmark", disabled: saving) {
                        saving = true; result = nil
                        Task {
                            do {
                                let pushEnabled = try await store.saveServer(.init(url: serverURL.trimmingCharacters(in: .whitespacesAndNewlines), accessToken: token.trimmingCharacters(in: .whitespacesAndNewlines)))
                                result = serverURL.isEmpty ? "Local mode is active." : pushEnabled ? "Connected. Start the Island again to enable background updates." : "Server connected, but its Apple push credentials are missing. Configure them before starting background tracking."
                            } catch { result = error.localizedDescription }
                            saving = false
                        }
                    }
                    if !store.configuration.url.isEmpty {
                        Button("Disconnect and use local mode") {
                            saving = true
                            Task {
                                do { _ = try await store.saveServer(.init(url: "", accessToken: "")); serverURL = ""; token = ""; result = "Disconnected. Local tracking remains available." }
                                catch { result = error.localizedDescription }
                                saving = false
                            }
                        }.font(.system(size: 12)).foregroundStyle(IslandTheme.secondary).disabled(saving)
                    }
                    if let result { NoticeView(text: result) }
                }.padding(18).background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 12) {
                    Text("ABOUT YOUR DATA").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(IslandTheme.secondary)
                    aboutRow("Transit system", "Charlottesville Area Transit")
                    aboutRow("Timetable", "Version \(store.engine?.catalog.version ?? "—")")
                    aboutRow("Valid through", store.engine?.catalog.validThrough ?? "Unknown")
                    Text("Saved stops stay on this phone. When connected, your chosen stops and Live Activity push token are sent to your server. No location permission is requested.")
                        .font(.system(size: 12)).foregroundStyle(IslandTheme.secondary)
                    Link("View CAT passenger tools ↗", destination: URL(string: "https://www.charlottesville.gov/544/Passenger-Tools")!)
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(IslandTheme.accent)
                }
                Text("Bus Island is an independent personal project, not an official CAT or ETA app. Arrival times are estimates.")
                    .font(.system(size: 11)).foregroundStyle(IslandTheme.secondary)
            }.padding(24)
        }
        .background(IslandTheme.background.ignoresSafeArea()).foregroundStyle(.white)
        .onAppear { serverURL = store.configuration.url; token = store.configuration.accessToken }
    }
    private func aboutRow(_ name: String, _ value: String) -> some View {
        HStack { Text(name).foregroundStyle(IslandTheme.secondary); Spacer(); Text(value) }.font(.system(size: 12))
    }
}
