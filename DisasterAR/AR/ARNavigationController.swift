import Foundation
import ARKit
import RealityKit
import Vision
import Combine

/// Owns the ARView, scans QRs off the live camera (offline via Vision), and renders
/// the evacuation path as arrows anchored to the scanned QR's known real-world position.
final class ARNavigationController: NSObject, ObservableObject, ARSessionDelegate {

    let arView = ARView(frame: .zero)
    let graph: VenueGraph
    let hazards: HazardStore
    private lazy var pathfinder = Pathfinder(graph: graph)

    @Published var statusText = "Scan a QR code to locate yourself"
    @Published var currentNode: String? = nil
    @Published var destination: String? = nil     // nil = "nearest safe exit" mode
    @Published var isEvacuationMode = true

    // Rich UI state
    @Published var destinationLabel: String? = nil
    @Published var distanceRemaining: Int = 0
    @Published var nextInstruction: String = ""
    @Published var arrived = false
    @Published var noSafeRoute = false
    @Published var isLocated = false

    private var pathAnchor: AnchorEntity?
    private var lastDetectionTime = Date.distantPast
    private var detecting = false
    private var cancellables = Set<AnyCancellable>()

    init(graph: VenueGraph, hazards: HazardStore) {
        self.graph = graph
        self.hazards = hazards
        super.init()
        configureSession()
        // Recompute the route whenever hazards change — the dynamic re-routing twist.
        hazards.$blockedNodes
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.recomputeRoute() }
            .store(in: &cancellables)
    }

    private func configureSession() {
        let config = ARWorldTrackingConfiguration()
        // .gravity avoids needing location permission; the scanned QR's `heading`
        // supplies orientation, so we don't depend on true-north compass alignment.
        config.worldAlignment = .gravity
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth) // better occlusion where available
        }
        arView.session.delegate = self
        arView.session.run(config)
    }

    // MARK: - QR detection (runs on device, no network)

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        // Throttle: scan ~3x/sec, and skip if a detection is in flight.
        guard !detecting, Date().timeIntervalSince(lastDetectionTime) > 0.33 else { return }
        detecting = true
        lastDetectionTime = Date()

        let pixelBuffer = frame.capturedImage
        let request = VNDetectBarcodesRequest { [weak self] req, _ in
            defer { self?.detecting = false }
            guard let self,
                  let results = req.results as? [VNBarcodeObservation],
                  let payloadString = results.first(where: { $0.symbology == .qr })?.payloadStringValue,
                  let payload = QRPayload.decode(payloadString) else { return }
            DispatchQueue.main.async { self.didScan(payload, in: frame) }
        }
        request.symbologies = [.qr]
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            try? handler.perform([request])
        }
    }

    /// Re-anchor to ground truth every time a QR is passed (kills odometry drift).
    private func didScan(_ payload: QRPayload, in frame: ARFrame) {
        guard graph.waypoint(payload.id) != nil else {
            statusText = "Unknown QR: \(payload.id)"; return
        }
        currentNode = payload.id
        isLocated = true
        statusText = "Located at \(graph.waypoint(payload.id)?.label ?? payload.id) — re-anchored"
        recomputeRoute(cameraTransform: frame.camera.transform, scannedHeading: payload.heading)
    }

    // MARK: - Routing + rendering

    func recomputeRoute() {
        recomputeRoute(cameraTransform: nil, scannedHeading: nil)
    }

    private func recomputeRoute(cameraTransform: simd_float4x4?, scannedHeading: Double?) {
        guard let start = currentNode else { return }
        let blocked = hazards.blockedNodes

        let path: [Waypoint]?
        if isEvacuationMode || destination == nil {
            path = pathfinder.nearestSafeExit(from: start, blocked: blocked)
        } else {
            path = pathfinder.findPath(from: start, to: destination!, blocked: blocked)
        }

        guard let route = path, route.count >= 1 else {
            noSafeRoute = true
            arrived = false
            destinationLabel = nil
            statusText = "⚠️ No safe route — all exits blocked. Shelter in place."
            AudioGuide.shared.speak("Warning. No safe route found. Shelter in place.")
            return
        }

        noSafeRoute = false
        let dest = route.last!
        destinationLabel = dest.label
        distanceRemaining = Int(pathfinder.pathLength(route))
        arrived = route.count == 1   // already at destination node
        statusText = arrived
            ? "You have arrived at \(dest.label)"
            : (isEvacuationMode ? "Evacuating to \(dest.label)" : "Navigating to \(dest.label)")

        renderPath(route, cameraTransform: cameraTransform ?? arView.session.currentFrame?.camera.transform,
                   scannedHeading: scannedHeading)
        announceNextTurn(route)
    }

    /// Lay out arrow entities in AR world space using floor-plan deltas from the scanned QR.
    private func renderPath(_ route: [Waypoint], cameraTransform: simd_float4x4?, scannedHeading: Double?) {
        pathAnchor?.removeFromParent()
        guard let start = route.first else { return }

        // Anchor at the user's current position on the floor.
        let anchor = AnchorEntity(world: cameraTransform?.columns.3.xyz ?? [0, 0, 0])
        // Rotate floor-plan (x,y) into AR world using the QR's known heading.
        let headingRad = Float((scannedHeading ?? 0) * .pi / 180)
        let rot = simd_quatf(angle: headingRad, axis: [0, 1, 0])

        for wp in route {
            // Floor-plan delta from start, converted to AR meters. Plan Y -> AR -Z (forward).
            let dx = Float(wp.x - start.x)
            let dz = Float(-(wp.y - start.y))
            let local = rot.act(SIMD3<Float>(dx, 0, dz))
            let arrow = makeArrow()
            arrow.position = SIMD3<Float>(local.x, -1.2, local.z) // ~1.2m below eye = floor level
            anchor.addChild(arrow)
        }
        arView.scene.addAnchor(anchor)
        pathAnchor = anchor
    }

    private func makeArrow() -> ModelEntity {
        let mesh = MeshResource.generateBox(size: [0.18, 0.02, 0.35], cornerRadius: 0.02)
        let mat = SimpleMaterial(color: .systemGreen, roughness: 0.3, isMetallic: false)
        return ModelEntity(mesh: mesh, materials: [mat])
    }

    private func announceNextTurn(_ route: [Waypoint]) {
        guard route.count >= 2 else {
            nextInstruction = "You have arrived"
            AudioGuide.shared.speak("You have arrived at the exit."); return
        }
        let next = route[1]
        let goingUp = next.level > route[0].level
        let goingDown = next.level < route[0].level
        var msg = "Head toward \(next.label)."
        if goingUp { msg = "Go up the stairs toward \(next.label)." }
        if goingDown { msg = "Go down toward \(next.label)." }
        nextInstruction = msg
        AudioGuide.shared.speak(msg)
    }
}

private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3(x, y, z) }
}
