import SwiftUI
import RealityKit

/// Bridges the RealityKit ARView into SwiftUI.
struct ARViewContainer: UIViewRepresentable {
    let controller: ARNavigationController

    func makeUIView(context: Context) -> ARView { controller.arView }
    func updateUIView(_ uiView: ARView, context: Context) {}
}
