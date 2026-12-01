import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: TransitStore
    @State private var adding = false
    @State private var settings = false
    @State private var editing: SavedTrack?

    var body: some View {
        VStack(spacing: 0) {
            if store.selectedTab == 0 {
                HomeView(onAdd: { adding = true }, onSettings: { settings = true }, onEdit: { editing = $0 })
            } else { BusMapView() }
            HStack(spacing: 10) {
                tab("Home", icon: "square.grid.2x2.fill", index: 0)
                tab("Map", icon: "map.fill", index: 1)
            }
            .padding(.horizontal, 36).padding(.top, 12).padding(.bottom, 8)
            .background(IslandTheme.background)
            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.07)).frame(height: 1) }
        }
        .background(IslandTheme.background.ignoresSafeArea())
        .foregroundStyle(.white)
        .sheet(isPresented: $adding) { AddTrackView(existing: nil).environmentObject(store) }
        .sheet(item: $editing) { AddTrackView(existing: $0).environmentObject(store) }
        .sheet(isPresented: $settings) { SettingsView().environmentObject(store) }
        .alert("Bus Island", isPresented: $store.showMessage) { Button("OK", role: .cancel) {} } message: { Text(store.message ?? "") }
        .onOpenURL { _ in store.selectedTab = 0 }
    }

    private func tab(_ name: String, icon: String, index: Int) -> some View {
        Button { store.selectedTab = index } label: {
            HStack(spacing: 8) { Image(systemName: icon); Text(name).fontWeight(.semibold) }
                .font(.system(size: 14)).padding(.vertical, 13).frame(maxWidth: .infinity)
                .foregroundStyle(store.selectedTab == index ? IslandTheme.accent : IslandTheme.secondary)
                .background(store.selectedTab == index ? IslandTheme.accent.opacity(0.08) : .clear, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(store.selectedTab == index ? .isSelected : [])
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: TransitStore
    let onAdd: () -> Void
    let onSettings: () -> Void
    let onEdit: (SavedTrack) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "bus.fill").foregroundStyle(IslandTheme.accent)
                        Text("BUS ISLAND").font(.system(size: 12, weight: .bold, design: .rounded)).tracking(2)
                    }
                    Spacer()
                    Button(action: onSettings) { Image(systemName: "slider.horizontal.3").font(.system(size: 18)).padding(10).background(IslandTheme.surface, in: Circle()) }
                        .buttonStyle(.plain).accessibilityLabel("Settings and background updates")
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your buses.").font(.system(size: 38, weight: .bold, design: .rounded)).tracking(-1.5)
                    Text("Less checking. More getting there.").font(.system(size: 15)).foregroundStyle(IslandTheme.secondary)
                }
                IslandControlView()
                HStack {
                    Text("SAVED TRACKING").font(.system(size: 11, weight: .semibold)).tracking(1.8).foregroundStyle(IslandTheme.secondary)
                    Spacer()
                    if !store.tracks.isEmpty { Text("\(store.tracks.count) saved").font(.caption).foregroundStyle(IslandTheme.secondary) }
                }
                .padding(.bottom, -10)
                if store.tracks.isEmpty { emptyState }
                else {
                    VStack(spacing: 12) {
                        ForEach(store.tracks) { track in
                            TrackingCard(track: track, onEdit: { onEdit(track) })
                        }
                    }
                }
                Button(action: onAdd) {
                    Label("Add tracking", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(IslandTheme.accent)
                        .frame(maxWidth: .infinity).padding(19)
                        .background(RoundedRectangle(cornerRadius: 20).strokeBorder(IslandTheme.accent.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                }.buttonStyle(.plain).disabled(store.engine == nil)
                if let notice = store.networkNotice { NoticeView(text: notice) }
                if store.catalogExpired { NoticeView(text: "This timetable has expired. Connect an updated background server or import a new CAT catalog before relying on scheduled arrivals.") }
                HStack(spacing: 7) {
                    Circle().fill(store.hasFreshData ? IslandTheme.accent : IslandTheme.secondary).frame(width: 5, height: 5)
                    Text(store.isRefreshing ? "Checking CAT…" : store.hasFreshData ? "CAT live feed · refreshes every 30 seconds" : "CAT · scheduled times when live data is unavailable")
                        .font(.system(size: 10)).foregroundStyle(IslandTheme.secondary)
                }.frame(maxWidth: .infinity).padding(.bottom, 12)
            }.padding(.horizontal, 24).padding(.top, 18)
        }
        .refreshable { await store.refresh() }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 15) {
            Image(systemName: "mappin.and.ellipse").font(.system(size: 32)).foregroundStyle(IslandTheme.accent)
            Text("Make your usual stop\none tap away.").font(.system(size: 22, weight: .semibold, design: .rounded))
            Text("Choose a bus line and stop. Give it a label like Home, School, or Work.")
                .font(.system(size: 14)).foregroundStyle(IslandTheme.secondary)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            .background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct IslandControlView: View {
    @EnvironmentObject private var store: TransitStore
    var body: some View { IslandControlContent(controller: store.island) }
}

private struct IslandControlContent: View {
    @EnvironmentObject private var store: TransitStore
    @ObservedObject var controller: IslandController
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                ZStack { Capsule().fill(.black).frame(width: 49, height: 24); Circle().fill(IslandTheme.accent).frame(width: 5, height: 5).offset(x: -13) }
                VStack(alignment: .leading, spacing: 3) {
                    Text("A glance is all it takes.").font(.system(size: 14, weight: .semibold))
                    Text(controller.isRunning ? controller.status : "Pin up to two buses to your Island.")
                        .font(.system(size: 11)).foregroundStyle(IslandTheme.secondary)
                }
                Spacer(minLength: 0)
            }
            if controller.isRunning {
                Button { Task { await controller.stop(using: store) } } label: {
                    Label("Stop Island", systemImage: "stop.circle").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(IslandTheme.accent).frame(maxWidth: .infinity).padding(12)
                        .background(IslandTheme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 13))
                }.buttonStyle(.plain)
            } else {
                Button { Task { await controller.start(using: store) } } label: {
                    HStack { Image(systemName: "sparkle"); Text("Start Island"); Spacer(); Image(systemName: "arrow.up.right") }
                        .font(.system(size: 14, weight: .semibold)).padding(13)
                        .foregroundStyle(IslandTheme.background)
                        .background(IslandTheme.accent, in: RoundedRectangle(cornerRadius: 13))
                }.buttonStyle(.plain).disabled(store.pinnedTracks.isEmpty)
                    .opacity(store.pinnedTracks.isEmpty ? 0.5 : 1)
            }
            if !store.configuration.isConfigured {
                Text("Local mode: fresh updates while open. Background updates can be connected in Settings.")
                    .font(.system(size: 10)).foregroundStyle(IslandTheme.secondary)
            }
        }.padding(18).background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 22))
    }
}

struct TrackingCard: View {
    @EnvironmentObject private var store: TransitStore
    let track: SavedTrack
    let onEdit: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            let predictions = store.arrivals[track.id] ?? []
            let next = predictions.first(where: { $0.time >= context.date.addingTimeInterval(-30) })
            let stale = next?.sourceTimestamp.map { context.date.timeIntervalSince1970 - $0 > 120 } ?? false
            let route = store.engine?.routesByID[track.routeID]
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label(track.label, systemImage: labelSymbol(track.label))
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(IslandTheme.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.white.opacity(0.04), in: Capsule())
                    Spacer()
                    Button { store.togglePin(track.id) } label: {
                        Image(systemName: track.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 14)).foregroundStyle(track.isPinned ? IslandTheme.accent : IslandTheme.secondary)
                            .frame(width: 34, height: 30)
                    }.buttonStyle(.plain).accessibilityLabel(track.isPinned ? "Unpin \(track.label) from Island" : "Pin \(track.label) to Island")
                    Button(action: onEdit) { Image(systemName: "ellipsis").font(.system(size: 18)).frame(width: 28, height: 30) }
                        .buttonStyle(.plain).foregroundStyle(IslandTheme.secondary).accessibilityLabel("Edit \(track.label) tracking")
                }
                HStack(alignment: .center, spacing: 14) {
                    RouteBadge(name: route?.displayName ?? track.routeID, color: route?.color ?? "C3F5AE")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.engine?.stopsByID[track.stopID]?.name ?? "Stop \(track.stopID)")
                            .font(.system(size: 15, weight: .semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Text(next?.headsign ?? "Stop #\(store.engine?.stopsByID[track.stopID]?.code ?? track.stopID)")
                            .font(.system(size: 11)).foregroundStyle(IslandTheme.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(stale ? "—" : next.map { $0.minutes(at: context.date) == 0 ? "Due" : "\($0.minutes(at: context.date))" } ?? "—")
                            .font(.system(size: 38, weight: .semibold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(IslandTheme.accent).contentTransition(.numericText())
                        Text(stale ? "refresh" : next == nil ? "no arrivals" : "min")
                            .font(.system(size: 10)).foregroundStyle(IslandTheme.secondary)
                    }.frame(minWidth: 54)
                }
                HStack {
                    Label(stale ? "Needs refresh" : next?.isRealtime == true ? "Live prediction" : "Scheduled", systemImage: next?.isRealtime == true && !stale ? "dot.radiowaves.left.and.right" : "clock")
                        .foregroundStyle(next?.isRealtime == true && !stale ? IslandTheme.accent : IslandTheme.secondary)
                    Spacer()
                    if let later = predictions.dropFirst().first { Text("Then \(later.time, style: .time)").foregroundStyle(IslandTheme.secondary) }
                }.font(.system(size: 10))
            }.padding(18).background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 23))
        }
    }
}
