import ActivityKit
import SwiftUI
import WidgetKit

private let mint = Color(red: 0.765, green: 0.961, blue: 0.682)

@main
struct BusIslandWidgetBundle: WidgetBundle {
    var body: some Widget { BusIslandLiveActivity() }
}

struct BusIslandLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BusActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Bus Island", systemImage: "bus.fill").font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(context.isStale ? "Open app to refresh" : context.state.remoteUpdates ? "Tracking your buses" : "Local countdown")
                        .font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                }
                HStack(alignment: .top, spacing: 16) {
                    ForEach(context.state.entries.prefix(2)) { entry in
                        IslandArrivalCell(entry: entry, stale: context.isStale)
                        if entry.id != context.state.entries.prefix(2).last?.id { Divider().overlay(.white.opacity(0.15)) }
                    }
                }
            }
            .padding(18).foregroundStyle(.white)
            .activityBackgroundTint(Color(red: 0.039, green: 0.063, blue: 0.094))
            .activitySystemActionForegroundColor(mint)
            .widgetURL(URL(string: "busisland://home"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Bus Island", systemImage: "bus.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(mint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.isStale ? "Refresh" : context.state.remoteUpdates ? "Tracking" : "Local")
                        .font(.system(size: 10)).foregroundStyle(.white.opacity(0.6))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(alignment: .top, spacing: 18) {
                        ForEach(context.state.entries.prefix(2)) { entry in IslandArrivalCell(entry: entry, stale: context.isStale) }
                    }.padding(.top, 10).padding(.bottom, 4)
                }
            } compactLeading: {
                if let first = context.state.entries.first {
                    if context.state.entries.count == 1 {
                        Label(first.routeName, systemImage: "bus.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(mint)
                    } else {
                        CompactArrival(entry: first, stale: context.isStale, showRoute: true)
                    }
                } else { Image(systemName: "bus.fill").foregroundStyle(mint) }
            } compactTrailing: {
                if let last = context.state.entries.last {
                    CompactArrival(entry: last, stale: context.isStale, showRoute: context.state.entries.count > 1)
                }
            } minimal: {
                Image(systemName: context.isStale ? "arrow.clockwise" : "bus.fill").foregroundStyle(mint)
            }
            .widgetURL(URL(string: "busisland://home"))
            .keylineTint(mint)
        }
    }
}

private struct IslandArrivalCell: View {
    let entry: IslandEntry
    let stale: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(entry.label) · \(entry.routeName)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
            Text(entry.stopName).font(.system(size: 10)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            IslandCountdown(epoch: entry.arrivalEpoch, stale: stale).font(.system(size: 27, weight: .semibold, design: .rounded)).foregroundStyle(mint)
            Text(stale ? "Open app to refresh" : entry.arrivalEpoch == nil ? "No upcoming arrivals" : entry.isRealtime ? "Live prediction" : "Scheduled")
                .font(.system(size: 9)).foregroundStyle(.white.opacity(0.6))
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CompactArrival: View {
    let entry: IslandEntry
    let stale: Bool
    let showRoute: Bool
    var body: some View {
        HStack(spacing: 4) {
            if showRoute { Text(entry.routeName).font(.system(size: 11, weight: .bold)).foregroundStyle(mint).lineLimit(1) }
            IslandCountdown(epoch: entry.arrivalEpoch, stale: stale)
                .font(.system(size: 11, weight: .semibold, design: .rounded)).frame(maxWidth: 43)
        }.accessibilityElement(children: .combine)
            .accessibilityLabel("\(entry.label), route \(entry.routeName), \(stale ? "data needs refresh" : entry.isRealtime ? "live arrival" : "scheduled arrival")")
    }
}

private struct IslandCountdown: View {
    let epoch: Double?
    let stale: Bool
    var body: some View {
        Group {
            if stale { Text("Refresh").font(.caption) }
            else if let epoch {
                let arrival = Date(timeIntervalSince1970: epoch)
                if arrival <= Date() { Text("Due") }
                else { Text(timerInterval: Date()...arrival, countsDown: true, showsHours: false).monospacedDigit() }
            } else { Text("—") }
        }.lineLimit(1).minimumScaleFactor(0.65)
    }
}
