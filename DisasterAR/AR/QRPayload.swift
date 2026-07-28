import Foundation

/// What each printed QR encodes. Example JSON stuck on a wall:
/// {"id":"L2_SEC12_ENT","x":45.2,"y":12.8,"level":2,"heading":90}
struct QRPayload: Codable {
    let id: String
    let x: Double
    let y: Double
    let level: Int
    let heading: Double

    static func decode(_ raw: String) -> QRPayload? {
        guard let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(QRPayload.self, from: data)
    }
}
