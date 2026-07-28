import SwiftUI

/// Mark nodes unsafe → live re-routing (the novel dynamic-hazard twist).
struct HazardReportView: View {
    let graph: VenueGraph
    @ObservedObject var hazards: HazardStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Tap a location to flag fire, smoke, or a collapse there. Everyone's route instantly avoids it.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Locations") {
                    ForEach(graph.waypoints) { wp in
                        Button {
                            withAnimation {
                                hazards.isBlocked(wp.id) ? hazards.clear(node: wp.id) : hazards.report(node: wp.id)
                            }
                        } label: {
                            HStack {
                                Image(systemName: icon(for: wp.kind))
                                    .foregroundStyle(.secondary).frame(width: 24)
                                Text(wp.label).foregroundStyle(.primary)
                                Spacer()
                                if hazards.isBlocked(wp.id) {
                                    Label("Hazard", systemImage: "flame.fill")
                                        .labelStyle(.iconOnly)
                                        .foregroundStyle(Theme.danger)
                                }
                            }
                        }
                    }
                }
                if !hazards.blockedNodes.isEmpty {
                    Section {
                        Button(role: .destructive) { hazards.reset() } label: {
                            Label("Clear all hazards", systemImage: "arrow.counterclockwise")
                        }
                    }
                }
            }
            .navigationTitle("Report Hazard")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func icon(for kind: Waypoint.Kind) -> String {
        switch kind {
        case .exit: return "figure.walk.departure"
        case .stair, .ramp: return "stairs"
        case .washroom: return "toilet"
        case .food: return "fork.knife"
        case .gate: return "door.left.hand.open"
        case .room: return "door.right.hand.closed"
        default: return "mappin"
        }
    }
}

/// Pick a specific destination (washroom, room, exit) instead of auto-evacuation.
struct DestinationView: View {
    let graph: VenueGraph
    @ObservedObject var controller: ARNavigationController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(graph.waypoints.filter { $0.kind != .junction }) { wp in
                Button {
                    controller.isEvacuationMode = false
                    controller.destination = wp.id
                    controller.recomputeRoute()
                    dismiss()
                } label: {
                    HStack {
                        Text(wp.label)
                        Spacer()
                        Text("L\(wp.level)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Choose Destination")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
