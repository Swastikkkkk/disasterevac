import Foundation

/// On-device A* over the bundled graph, with HAZARD AWARENESS.
/// Blocked nodes are skipped entirely, so the path routes around fire/collapse.
struct Pathfinder {
    let graph: VenueGraph
    private let adjacency: [String: [(to: String, distance: Double, isStairs: Bool)]]

    init(graph: VenueGraph) {
        self.graph = graph
        self.adjacency = graph.adjacency()
    }

    /// Straight-line heuristic (meters). Levels are penalised so cross-floor stays admissible-ish.
    private func heuristic(_ a: Waypoint, _ b: Waypoint) -> Double {
        let dx = a.x - b.x, dy = a.y - b.y
        let levelPenalty = Double(abs(a.level - b.level)) * 5.0
        return (dx * dx + dy * dy).squareRoot() + levelPenalty
    }

    /// Returns ordered list of waypoints from `start` to `goal`, or nil if unreachable (e.g. all exits blocked).
    /// `blocked` = hazard node IDs to avoid. `stairsPenalty` discourages (not forbids) stairs.
    func findPath(from start: String, to goal: String,
                  blocked: Set<String> = [], stairsPenalty: Double = 3.0) -> [Waypoint]? {
        guard let startWp = graph.waypoint(start), let goalWp = graph.waypoint(goal),
              !blocked.contains(start), !blocked.contains(goal) else { return nil }

        var open = PriorityQueue()
        var gScore: [String: Double] = [start: 0]
        var cameFrom: [String: String] = [:]
        open.push(start, priority: heuristic(startWp, goalWp))

        while let current = open.pop() {
            if current == goal { return reconstruct(cameFrom, current) }
            let currentG = gScore[current] ?? .infinity

            for edge in adjacency[current] ?? [] {
                if blocked.contains(edge.to) { continue } // route around hazards
                let stepCost = edge.distance + (edge.isStairs ? stairsPenalty : 0)
                let tentative = currentG + stepCost
                if tentative < (gScore[edge.to] ?? .infinity) {
                    cameFrom[edge.to] = current
                    gScore[edge.to] = tentative
                    if let n = graph.waypoint(edge.to) {
                        open.push(edge.to, priority: tentative + heuristic(n, goalWp))
                    }
                }
            }
        }
        return nil // unreachable
    }

    /// Convenience: nearest reachable EXIT that isn't blocked. This is the evacuation entry point.
    func nearestSafeExit(from start: String, blocked: Set<String>) -> [Waypoint]? {
        let exits = graph.waypoints.filter { $0.kind == .exit && !blocked.contains($0.id) }
        var best: [Waypoint]? = nil
        var bestLen = Double.infinity
        for exit in exits {
            if let path = findPath(from: start, to: exit.id, blocked: blocked) {
                let len = pathLength(path)
                if len < bestLen { bestLen = len; best = path }
            }
        }
        return best
    }

    func pathLength(_ path: [Waypoint]) -> Double {
        guard path.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<path.count {
            let a = path[i-1], b = path[i]
            total += ((a.x - b.x)*(a.x - b.x) + (a.y - b.y)*(a.y - b.y)).squareRoot()
        }
        return total
    }

    private func reconstruct(_ cameFrom: [String: String], _ end: String) -> [Waypoint] {
        var ids = [end]
        var cur = end
        while let prev = cameFrom[cur] { ids.append(prev); cur = prev }
        return ids.reversed().compactMap { graph.waypoint($0) }
    }
}

/// Tiny binary-heap priority queue (min-heap) for A*.
private struct PriorityQueue {
    private var heap: [(node: String, priority: Double)] = []

    var isEmpty: Bool { heap.isEmpty }

    mutating func push(_ node: String, priority: Double) {
        heap.append((node, priority))
        siftUp(heap.count - 1)
    }

    mutating func pop() -> String? {
        guard !heap.isEmpty else { return nil }
        heap.swapAt(0, heap.count - 1)
        let item = heap.removeLast()
        if !heap.isEmpty { siftDown(0) }
        return item.node
    }

    private mutating func siftUp(_ i: Int) {
        var child = i
        while child > 0 {
            let parent = (child - 1) / 2
            if heap[child].priority < heap[parent].priority {
                heap.swapAt(child, parent); child = parent
            } else { break }
        }
    }

    private mutating func siftDown(_ i: Int) {
        var parent = i
        let n = heap.count
        while true {
            let l = 2*parent + 1, r = 2*parent + 2
            var smallest = parent
            if l < n && heap[l].priority < heap[smallest].priority { smallest = l }
            if r < n && heap[r].priority < heap[smallest].priority { smallest = r }
            if smallest == parent { break }
            heap.swapAt(parent, smallest); parent = smallest
        }
    }
}
