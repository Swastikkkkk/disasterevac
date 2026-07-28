import Foundation
import Combine

/// The dynamic twist: hazards block nodes/edges so A* re-routes around danger in real time.
/// A hazard can be reported locally (user taps "fire here") or received via a warden broadcast.
final class HazardStore: ObservableObject {
    /// Waypoint IDs that are currently unsafe (fire, collapse, smoke, crowd crush).
    @Published private(set) var blockedNodes: Set<String> = []

    /// Optional peer-to-peer mesh. When set, local reports fan out to every nearby phone.
    weak var mesh: HazardMesh?

    /// `propagate` is false when the change ARRIVED from a peer (avoids broadcast echo loops).
    func report(node id: String, propagate: Bool = true) {
        let (inserted, _) = blockedNodes.insert(id)
        if inserted && propagate { mesh?.broadcast(block: id) }
    }

    func clear(node id: String, propagate: Bool = true) {
        if blockedNodes.remove(id) != nil && propagate { mesh?.broadcast(clear: id) }
    }

    func reset() {
        let ids = blockedNodes
        blockedNodes.removeAll()
        ids.forEach { mesh?.broadcast(clear: $0) }
    }

    func isBlocked(_ id: String) -> Bool { blockedNodes.contains(id) }
}
