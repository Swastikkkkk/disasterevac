import Foundation

/// The entire bundled venue: nodes + edges. Loaded once from venue.json. Fully offline.
struct VenueGraph: Codable {
    let name: String
    let waypoints: [Waypoint]
    let edges: [Edge]

    private var nodeIndex: [String: Waypoint] { Dictionary(uniqueKeysWithValues: waypoints.map { ($0.id, $0) }) }

    /// adjacency: nodeID -> [(neighborID, distance, isStairs)]
    func adjacency() -> [String: [(to: String, distance: Double, isStairs: Bool)]] {
        var adj: [String: [(String, Double, Bool)]] = [:]
        for e in edges {
            adj[e.from, default: []].append((e.to, e.distance, e.isStairs))
            adj[e.to, default: []].append((e.from, e.distance, e.isStairs)) // undirected
        }
        return adj
    }

    func waypoint(_ id: String) -> Waypoint? { nodeIndex[id] }

    /// Load bundled venue.json from the app bundle.
    static func loadBundled(named name: String = "venue") -> VenueGraph {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let graph = try? JSONDecoder().decode(VenueGraph.self, from: data) else {
            fatalError("Could not load \(name).json — make sure it's added to the app target.")
        }
        return graph
    }
}
