import Foundation
import MultipeerConnectivity
import NearbyInteraction
import Observation
import SeukkuKit
import os

private let swapLog = Logger(subsystem: "app.seukku", category: "swap")

/// Tap-to-give, like NameDrop but for stickers. Both phones open the swap screen; they find each other on the
/// local network (MultipeerConnectivity, encrypted) and measure the distance with Nearby Interaction (UWB).
/// When the tops touch, the giver sends a copy of the sticker.
///
/// Phones without precise distance (no UWB, or the Simulator) get a "Give" button once the friend is found.
@Observable @MainActor
final class NearbySwap: NSObject {
    enum Role: Equatable {
        case giving(StickerGift)
        case receiving
        /// Adding each other as close friends: both phones send their friend card.
        case befriending(FriendCard)
    }

    enum Phase: Equatable {
        case idle
        case searching
        case found(String)
        case sent(String)
        case received(StickerGift)
        case befriended(FriendCard)
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    /// Latest distance to the friend in metres, when precise distance is available.
    private(set) var distance: Float?
    let supportsDistance = NISession.deviceCapabilities.supportsPreciseDistanceMeasurement

    static let serviceType = "seukku-swap"

    @ObservationIgnored private var role: Role = .receiving
    @ObservationIgnored private var myPeer: MCPeerID?
    @ObservationIgnored private var session: MCSession?
    @ObservationIgnored private var advertiser: MCNearbyServiceAdvertiser?
    @ObservationIgnored private var browser: MCNearbyServiceBrowser?
    @ObservationIgnored private var ni: NISession?
    @ObservationIgnored private var detector = TouchDetector()
    @ObservationIgnored private var friendPeer: MCPeerID?

    func start(_ role: Role, name: String) {
        stop()
        self.role = role
        detector.reset()
        sentCard = false
        distance = nil
        // A fresh peer each time, so a stale connection never carries over.
        let peer = MCPeerID(displayName: String(name.prefix(40)).isEmpty ? "A friend" : String(name.prefix(40)))
        myPeer = peer
        let session = MCSession(peer: peer, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        self.session = session
        let info = ["id": UUID().uuidString]
        advertiser = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: info, serviceType: Self.serviceType)
        advertiser?.delegate = self
        advertiser?.startAdvertisingPeer()
        browser = MCNearbyServiceBrowser(peer: peer, serviceType: Self.serviceType)
        browser?.delegate = self
        browser?.startBrowsingForPeers()
        myID = info["id"]!
        phase = .searching
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
        ni?.invalidate()
        advertiser = nil; browser = nil; session = nil; ni = nil; friendPeer = nil
        if case .received = phase { return }
        phase = .idle
    }

    /// The fallback for phones that can't measure distance: send as soon as the friend is found.
    func giveNow() {
        guard let session, let friendPeer else { return }
        switch role {
        case .giving(let gift): send(.gift(gift), to: friendPeer, in: session)
        case .befriending(let card): sentCard = true; send(.card(card), to: friendPeer, in: session)
        case .receiving: break
        }
    }

    @ObservationIgnored private var sentCard = false

    // MARK: Internals

    @ObservationIgnored private var myID = ""

    private func send(_ message: SwapMessage, to peer: MCPeerID, in session: MCSession) {
        do { try session.send(message.encoded(), toPeers: [peer], with: .reliable) }
        catch { swapLog.error("Send failed: \(error.localizedDescription, privacy: .public)") }
    }

    fileprivate func connected(_ peer: MCPeerID) {
        friendPeer = peer
        phase = .found(peer.displayName)
        guard supportsDistance, let session else { return }
        let ni = NISession()
        ni.delegate = self
        self.ni = ni
        if let token = ni.discoveryToken,
           let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) {
            send(.token(data), to: peer, in: session)
        }
    }

    fileprivate func lost(_ peer: MCPeerID) {
        guard peer == friendPeer else { return }
        friendPeer = nil
        distance = nil
        if case .found = phase { phase = .searching }
    }

    fileprivate func receive(_ data: Data, from peer: MCPeerID) {
        guard let message = try? SwapMessage.decode(data) else { return }
        switch message {
        case .token(let tokenData):
            guard let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: tokenData) else { return }
            ni?.run(NINearbyPeerConfiguration(peerToken: token))
        case .gift(let gift):
            guard role == .receiving else { return }
            phase = .received(gift)
            if let session { send(.thanks(gift.id), to: peer, in: session) }
        case .thanks:
            phase = .sent(peer.displayName)
            ni?.invalidate()
        case .card(let card):
            guard case .befriending(let mine) = role else { return }
            // Both people opened "Add nearby", so send mine back if I haven't yet.
            if !sentCard, let session { sentCard = true; send(.card(mine), to: peer, in: session) }
            phase = .befriended(card)
        }
    }

    fileprivate func measured(_ metres: Float?) {
        distance = metres
        guard detector.update(distance: metres) else { return }
        if case .receiving = role { return }
        giveNow()   // the tops touched
    }
}

// MARK: - MultipeerConnectivity

extension NearbySwap: MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        nonisolated(unsafe) let peer = peerID
        Task { @MainActor in
            switch state {
            case .connected: self.connected(peer)
            case .notConnected: self.lost(peer)
            default: break
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        nonisolated(unsafe) let peer = peerID
        Task { @MainActor in self.receive(data, from: peer) }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: (any Error)?) {}

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                                withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        nonisolated(unsafe) let handler = invitationHandler
        Task { @MainActor in
            // One friend at a time: accept only while nobody is connected yet.
            let ok = self.friendPeer == nil && self.session != nil
            swapLog.notice("Invitation from a nearby phone: \(ok ? "accepted" : "declined", privacy: .public)")
            handler(ok, ok ? self.session : nil)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        nonisolated(unsafe) let peer = peerID
        let theirID = info?["id"] ?? peerID.displayName
        Task { @MainActor in
            guard self.friendPeer == nil, let session = self.session,
                  SwapRole.shouldInvite(myID: self.myID, peerID: theirID) else { return }
            swapLog.notice("Inviting a nearby phone")
            self.browser?.invitePeer(peer, to: session, withContext: nil, timeout: 20)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: any Error) {
        let message = error.localizedDescription
        Task { @MainActor in self.phase = .failed(message) }
    }
}

// MARK: - Nearby Interaction

extension NearbySwap: NISessionDelegate {
    nonisolated func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) {
        let metres = nearbyObjects.first?.distance
        Task { @MainActor in self.measured(metres) }
    }

    nonisolated func session(_ session: NISession, didRemove nearbyObjects: [NINearbyObject], reason: NINearbyObject.RemovalReason) {
        Task { @MainActor in self.measured(nil) }
    }

    nonisolated func session(_ session: NISession, didInvalidateWith error: any Error) {
        swapLog.notice("Nearby Interaction ended: \(error.localizedDescription, privacy: .public)")
    }
}
