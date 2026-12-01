import SwiftUI

struct AddTrackView: View {
    @EnvironmentObject private var store: TransitStore
    @Environment(\.dismiss) private var dismiss
    let existing: SavedTrack?
    @State private var routeID = ""
    @State private var stopID = ""
    @State private var directionID: Int?
    @State private var routeQuery = ""
    @State private var stopQuery = ""
    @State private var label = "Home"
    @State private var selectedPreset = "Home"
    @State private var confirmDelete = false

    init(existing: SavedTrack?) {
        self.existing = existing
        _routeID = State(initialValue: existing?.routeID ?? "")
        _stopID = State(initialValue: existing?.stopID ?? "")
        _directionID = State(initialValue: existing?.directionID)
        _label = State(initialValue: existing?.label ?? "Home")
        let label = existing?.label ?? "Home"
        _selectedPreset = State(initialValue: ["Home", "School", "Work"].contains(label) ? label : "Custom")
    }

    private var routes: [BusRoute] {
        (store.engine?.catalog.routes ?? []).filter { routeQuery.isEmpty || "\($0.displayName) \($0.longName)".localizedCaseInsensitiveContains(routeQuery) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }
    private var stops: [BusStop] {
        guard let route = store.engine?.routesByID[routeID] else { return [] }
        let allowed = Set(route.stopIDs)
        return (store.engine?.catalog.stops ?? []).filter {
            allowed.contains($0.id) && (stopQuery.isEmpty || "\($0.name) \($0.code)".localizedCaseInsensitiveContains(stopQuery))
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    private var directions: [(id: Int, name: String)] { store.engine?.directions(routeID: routeID, stopID: stopID) ?? [] }
    private var canSave: Bool { !routeID.isEmpty && !stopID.isEmpty && !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(.plain).foregroundStyle(IslandTheme.secondary)
                Spacer()
                if existing != nil { Button("Delete", role: .destructive) { confirmDelete = true }.buttonStyle(.plain).foregroundStyle(.red.opacity(0.9)) }
            }.font(.system(size: 14, weight: .medium)).padding(.horizontal, 24).padding(.top, 24)
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(existing == nil ? "Add tracking." : "Edit tracking.")
                            .font(.system(size: 34, weight: .bold, design: .rounded)).tracking(-1)
                        Text("Your bus. Your stop. Ready when you are.").font(.system(size: 13)).foregroundStyle(IslandTheme.secondary)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        selectionColumn(title: "BUS LINE", query: $routeQuery, placeholder: "Name or number", count: routes.count) {
                            ForEach(routes) { route in
                                Button {
                                    if routeID != route.id { routeID = route.id; stopID = ""; directionID = nil; stopQuery = "" }
                                } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack { RouteBadge(name: route.displayName, color: route.color, small: true); Spacer(minLength: 0); if routeID == route.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(IslandTheme.accent) } }
                                        Text(route.longName).font(.system(size: 11)).foregroundStyle(IslandTheme.secondary).lineLimit(2)
                                    }.padding(12).frame(maxWidth: .infinity, minHeight: 89, alignment: .leading)
                                        .background(routeID == route.id ? IslandTheme.accent.opacity(0.08) : IslandTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(routeID == route.id ? IslandTheme.accent.opacity(0.5) : .clear, lineWidth: 1))
                                }.buttonStyle(.plain).accessibilityLabel("Route \(route.displayName), \(route.longName)")
                            }
                        }
                        selectionColumn(title: "BUS STOP", query: $stopQuery, placeholder: "Name or stop #", count: stops.count) {
                            if routeID.isEmpty {
                                Text("Choose a bus line first.").font(.system(size: 13)).foregroundStyle(IslandTheme.secondary).padding(15)
                            } else {
                                ForEach(stops) { stop in
                                    Button { stopID = stop.id; directionID = nil } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack { Image(systemName: "mappin").foregroundStyle(IslandTheme.accent); Spacer(minLength: 0); if stopID == stop.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(IslandTheme.accent) } }
                                            Text(stop.name).font(.system(size: 12, weight: .medium)).lineLimit(3).multilineTextAlignment(.leading)
                                            Text("#\(stop.code)").font(.system(size: 10)).foregroundStyle(IslandTheme.secondary)
                                        }.padding(12).frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
                                            .background(stopID == stop.id ? IslandTheme.accent.opacity(0.08) : IslandTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                                            .overlay(RoundedRectangle(cornerRadius: 15).stroke(stopID == stop.id ? IslandTheme.accent.opacity(0.5) : .clear, lineWidth: 1))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }.frame(height: 302)
                    if !stopID.isEmpty && directions.count > 1 {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionTitle("DIRECTION")
                            Picker("Direction", selection: $directionID) {
                                Text("Any direction").tag(Int?.none)
                                ForEach(directions, id: \.id) { d in Text(d.name).tag(Optional(d.id)) }
                            }.tint(IslandTheme.accent).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("GIVE IT A LABEL")
                        HStack(spacing: 8) {
                            ForEach(["Home", "School", "Work", "Custom"], id: \.self) { preset in
                                Button { selectedPreset = preset; label = preset == "Custom" ? "" : preset } label: {
                                    Text(preset).font(.system(size: 12, weight: .medium)).padding(.vertical, 11).frame(maxWidth: .infinity)
                                        .foregroundStyle(selectedPreset == preset ? IslandTheme.background : IslandTheme.secondary)
                                        .background(selectedPreset == preset ? IslandTheme.accent : IslandTheme.surface, in: Capsule())
                                }.buttonStyle(.plain)
                            }
                        }
                        if selectedPreset == "Custom" {
                            TextField("e.g. Morning commute", text: $label).font(.system(size: 15))
                                .padding(15).background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                                .onChange(of: label) { _, value in if value.count > 24 { label = String(value.prefix(24)) } }
                        }
                    }
                    if let stop = store.engine?.stopsByID[stopID], let route = store.engine?.routesByID[routeID] {
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(IslandTheme.accent)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Route \(route.displayName) · \(label.isEmpty ? "Your label" : label)").font(.system(size: 13, weight: .semibold))
                                Text(stop.name).font(.system(size: 11)).foregroundStyle(IslandTheme.secondary)
                            }
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(IslandTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                }.padding(24)
            }
            PrimaryButton(title: existing == nil ? "Save tracking" : "Save changes", icon: "checkmark", disabled: !canSave) {
                var track = existing ?? SavedTrack(routeID: routeID, stopID: stopID, label: label, isPinned: store.pinnedTracks.count < 2)
                track.routeID = routeID; track.stopID = stopID; track.directionID = directionID
                track.label = String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
                store.save(track); dismiss()
            }.padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 20)
        }
        .background(IslandTheme.background.ignoresSafeArea()).foregroundStyle(.white)
        .confirmationDialog("Delete this saved bus?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete tracking", role: .destructive) { if let existing { store.remove(existing.id) }; dismiss() }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold)).tracking(1.8).foregroundStyle(IslandTheme.secondary)
    }
    private func selectionColumn<Content: View>(title: String, query: Binding<String>, placeholder: String, count: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(title)
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").font(.system(size: 10)).foregroundStyle(IslandTheme.secondary)
                TextField(placeholder, text: query).textFieldStyle(.plain).font(.system(size: 11)).autocorrectionDisabled()
            }.padding(11).background(IslandTheme.raised, in: RoundedRectangle(cornerRadius: 12))
            ScrollView {
                LazyVStack(spacing: 8) {
                    content()
                    if count == 0 && !(title == "BUS STOP" && routeID.isEmpty) {
                        Text("No matches").font(.caption).foregroundStyle(IslandTheme.secondary).padding(14)
                    }
                }
            }.scrollIndicators(.hidden)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
