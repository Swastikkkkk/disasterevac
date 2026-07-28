import SwiftUI

struct ContentView: View {
    @StateObject private var hazards: HazardStore
    @StateObject private var controller: ARNavigationController
    @StateObject private var mesh = HazardMesh()
    @State private var showHazardSheet = false
    @State private var showDestinationSheet = false
    @State private var pulse = false

    private let graph: VenueGraph

    init() {
        let g = VenueGraph.loadBundled()
        let h = HazardStore()
        self.graph = g
        _hazards = StateObject(wrappedValue: h)
        _controller = StateObject(wrappedValue: ARNavigationController(graph: g, hazards: h))
    }

    var body: some View {
        ZStack {
            ARViewContainer(controller: controller)
                .ignoresSafeArea()

            // Red vignette when evacuating / danger — visceral cue.
            if controller.isEvacuationMode && controller.isLocated {
                dangerVignette
            }

            VStack(spacing: 14) {
                topBanner
                Spacer()
                if !controller.isLocated {
                    scanPrompt
                } else if controller.noSafeRoute {
                    shelterCard
                } else if controller.arrived {
                    arrivedCard
                } else {
                    navCard
                }
                controls
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .onAppear {
            pulse = true
            hazards.mesh = mesh
            mesh.start(store: hazards)
        }
        .onDisappear { mesh.stop() }
        .sheet(isPresented: $showHazardSheet) {
            HazardReportView(graph: graph, hazards: hazards)
        }
        .sheet(isPresented: $showDestinationSheet) {
            DestinationView(graph: graph, controller: controller)
        }
    }

    // MARK: - Pieces

    private var dangerVignette: some View {
        RadialGradient(colors: [.clear, Theme.danger.opacity(0.28)],
                       center: .center, startRadius: 180, endRadius: 520)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }

    private var topBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill((controller.isEvacuationMode ? Theme.danger : Theme.safe).opacity(0.9))
                    .frame(width: 42, height: 42)
                    .scaleEffect(pulse ? 1.08 : 0.94)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulse)
                Image(systemName: controller.isEvacuationMode ? "exclamationmark.triangle.fill" : "location.fill")
                    .foregroundStyle(.white).font(.system(size: 18, weight: .bold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(controller.isEvacuationMode ? "EVACUATION MODE" : "NAVIGATION")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(controller.isEvacuationMode ? Theme.danger : Theme.safe)
                Text(controller.statusText)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            Spacer()
            VStack(spacing: 2) {
                Image(systemName: mesh.connectedPeers > 0 ? "dot.radiowaves.left.and.right" : "wifi.slash")
                    .foregroundStyle(mesh.connectedPeers > 0 ? Theme.safe : .white.opacity(0.4))
                Text("\(mesh.connectedPeers)")
                    .font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .background(Theme.glassTint)
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private var scanPrompt: some View {
        GlassCard {
            VStack(spacing: 12) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 54, weight: .light))
                    .foregroundStyle(.white)
                    .scaleEffect(pulse ? 1.05 : 0.95)
                    .animation(.easeInOut(duration: 1).repeatForever(autoreverses: true), value: pulse)
                Text("Point at any location QR code")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                Text("We'll pinpoint you and draw the safe path — no internet needed.")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var navCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    metric(icon: "figure.walk", value: "\(controller.distanceRemaining)m", label: "remaining")
                    Divider().frame(height: 40).overlay(.white.opacity(0.2))
                    metric(icon: "flag.checkered", value: controller.destinationLabel ?? "—", label: "destination", wide: true)
                }
                HStack(spacing: 10) {
                    Image(systemName: "arrow.turn.up.right")
                        .font(.title2.weight(.bold)).foregroundStyle(Theme.safe)
                    Text(controller.nextInstruction.isEmpty ? "Follow the green arrows" : controller.nextInstruction)
                        .font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(12)
                .background(Theme.safe.opacity(0.18))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var arrivedCard: some View {
        GlassCard {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 50)).foregroundStyle(Theme.safe)
                Text("You've reached safety")
                    .font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(.white)
                Text(controller.destinationLabel ?? "")
                    .font(.headline).foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var shelterCard: some View {
        GlassCard {
            VStack(spacing: 10) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 46)).foregroundStyle(Theme.danger)
                Text("No safe route available")
                    .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(.white)
                Text("All exits are blocked. Shelter in place, stay low, await rescue.")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            ActionButton(title: "Evacuate", systemImage: "figure.run", tint: Theme.danger) {
                controller.isEvacuationMode = true
                controller.destination = nil
                controller.recomputeRoute()
            }
            ActionButton(title: "Destination", systemImage: "mappin.and.ellipse", tint: Theme.safe) {
                showDestinationSheet = true
            }
            Button { showHazardSheet = true } label: {
                Image(systemName: "flame.fill")
                    .font(.title2.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Theme.warn.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func metric(icon: String, value: String, label: String, wide: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(.white.opacity(0.7))
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(.white).lineLimit(1)
                Text(label).font(.caption2).foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
    }
}
