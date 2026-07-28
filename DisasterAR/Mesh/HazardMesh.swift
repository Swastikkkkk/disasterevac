import Foundation
import MultipeerConnectivity

/// Offline peer-to-peer hazard broadcast over MultipeerConnectivity (Bluetooth/peer WiFi,
/// NO internet/router needed). A warden — or any user — flags a hazard, and every nearby
/// phone reroutes instantly. This is the "warden broadcast" that makes evacuation collective.
final class HazardMesh: NSObject, ObservableObject {

    private let serviceType = "disaster-haz"          // must be <= 15 chars, lowercase + hyphen
    private let myPeerID = MCPeerID(displayName: UUID().uuidString.prefix(8).description)
    private lazy var session = MCSession(peer: myPeerID, securityIdentity: nil, encryptionPreference: .optional)
    private lazy var advertiser = MCNearbyServiceAdvertiser(peer: myPeerID, discoveryInfo: nil, serviceType: serviceType)
    private lazy var browser = MCNearbyServiceBrowser(peer: myPeerID, serviceType: serviceType)

    private weak var store: HazardStore?
    @Published var connectedPeers = 0

    /// One wire message: block or clear a node.
    private struct HazardMessage: Codable {
        enum Action: String, Codable { case block, clear }
        let action: Action
        let nodeID: String
    }

    func start(store: HazardStore) {
        self.store = store
        session.delegate = self
        advertiser.delegate = self
        browser.delegate = self
        advertiser.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func stop() {
        advertiser.stopAdvertisingPeer()
        browser.stopBrowsingForPeers()
        session.disconnect()
    }

    /// Broadcast a local hazard change to all peers.
    func broadcast(block nodeID: String) { send(.init(action: .block, nodeID: nodeID)) }
    func broadcast(clear nodeID: String) { send(.init(action: .clear, nodeID: nodeID)) }

    private func send(_ msg: HazardMessage) {
        guard !session.connectedPeers.isEmpty, let data = try? JSONEncoder().encode(msg) else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: .reliable)
    }
}

// MARK: - MCSessionDelegate
extension HazardMesh: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async { self.connectedPeers = session.connectedPeers.count }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let msg = try? JSONDecoder().decode(HazardMessage.self, from: data) else { return }
        DispatchQueue.main.async {
            switch msg.action {
            case .block: self.store?.report(node: msg.nodeID, propagate: false)
            case .clear: self.store?.clear(node: msg.nodeID, propagate: false)
            }
        }
    }

    func session(_ s: MCSession, didReceive stream: InputStream, withName n: String, fromPeer p: MCPeerID) {}
    func session(_ s: MCSession, didStartReceivingResourceWithName n: String, fromPeer p: MCPeerID, with prog: Progress) {}
    func session(_ s: MCSession, didFinishReceivingResourceWithName n: String, fromPeer p: MCPeerID, at url: URL?, withError e: Error?) {}
}

// MARK: - Advertiser / Browser: auto-connect any nearby peer
extension HazardMesh: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ a: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer p: MCPeerID,
                    withContext c: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(true, session)
    }
}

extension HazardMesh: MCNearbyServiceBrowserDelegate {
    func browser(_ b: MCNearbyServiceBrowser, foundPeer p: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        b.invitePeer(p, to: session, withContext: nil, timeout: 10)
    }
    func browser(_ b: MCNearbyServiceBrowser, lostPeer p: MCPeerID) {}
}
