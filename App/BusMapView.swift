import MapKit
import SwiftUI

struct BusMapView: View {
    @EnvironmentObject private var store: TransitStore
    @State private var onlySaved = true
    @State private var position: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 38.035, longitude: -78.49),
        span: MKCoordinateSpan(latitudeDelta: 0.075, longitudeDelta: 0.075)))

    private var visibleVehicles: [VehicleLocation] {
        let routeIDs = Set(store.tracks.map(\.routeID))
        return store.vehicles.filter { vehicle in
            !onlySaved || routeIDs.contains(vehicle.routeID ?? store.engine?.tripsByID[vehicle.tripID]?.routeID ?? "")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 7) {
                    Text("On the move.").font(.system(size: 32, weight: .bold, design: .rounded)).tracking(-1)
                    Text("Fresh GPS positions from CAT.").font(.system(size: 13)).foregroundStyle(IslandTheme.secondary)
                }
                Spacer()
                Button { Task { await store.refresh() } } label: { Image(systemName: "arrow.clockwise").padding(12).background(IslandTheme.surface, in: Circle()) }
                    .buttonStyle(.plain).accessibilityLabel("Refresh bus locations")
            }
            Toggle("Only my saved routes", isOn: $onlySaved).font(.system(size: 13)).tint(IslandTheme.accent)
            Map(position: $position) {
                ForEach(visibleVehicles) { bus in
                    Annotation("Bus \(bus.id)", coordinate: CLLocationCoordinate2D(latitude: bus.latitude, longitude: bus.longitude)) {
                        VStack(spacing: 3) {
                            Image(systemName: "bus.fill").font(.system(size: 13, weight: .bold))
                            Text(store.engine?.routesByID[bus.routeID ?? store.engine?.tripsByID[bus.tripID]?.routeID ?? ""]?.displayName ?? "CAT").font(.system(size: 10, weight: .bold))
                        }.padding(9).foregroundStyle(IslandTheme.background).background(IslandTheme.accent, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                ForEach(store.tracks) { track in
                    if let stop = store.engine?.stopsByID[track.stopID] {
                        Marker(track.label + " · " + stop.name, systemImage: "mappin", coordinate: CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)).tint(.orange)
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControls { MapCompass(); MapScaleView() }
            .clipShape(RoundedRectangle(cornerRadius: 25))
            if visibleVehicles.isEmpty { NoticeView(text: onlySaved && store.tracks.isEmpty ? "Save a bus on Home, or turn off the filter to see all CAT buses." : "No fresh bus positions match this view. Positions older than two minutes are hidden.") }
            Text("\(visibleVehicles.count) buses shown · location age under 2 minutes")
                .font(.system(size: 10)).foregroundStyle(IslandTheme.secondary).padding(.bottom, 12)
        }.padding(.horizontal, 24).padding(.top, 24)
    }
}
