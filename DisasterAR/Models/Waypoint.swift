import Foundation

/// A single node in the venue graph. Coordinates are in METERS on a floor-plan grid.
/// `heading` is the compass-style facing (degrees, 0 = +Y / "north" on the plan)
/// that a QR sticker faces — used to align the AR world to the real world when scanned.
struct Waypoint: Codable, Identifiable, Equatable {
    let id: String          // e.g. "L2_SEC12_ENT"
    let x: Double           // meters, floor-plan X
    let y: Double           // meters, floor-plan Y
    let level: Int          // floor number
    let heading: Double     // degrees the QR faces (0..360)
    let kind: Kind
    let label: String       // human name, e.g. "Section 12 Entrance"

    enum Kind: String, Codable {
        case gate, junction, stair, ramp, washroom, food, seat, exit, room, generic
    }

    static func == (lhs: Waypoint, rhs: Waypoint) -> Bool { lhs.id == rhs.id }
}

/// A walkable connection between two waypoints.
struct Edge: Codable {
    let from: String
    let to: String
    let distance: Double     // meters
    let isStairs: Bool       // true if this edge changes level via stairs/ramp
}
