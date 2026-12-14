import Foundation
import SwiftUI

/// Where the key panels and top-bar controls sit on screen, for the tours' alignment checks.
/// Off in play: `measured` then adds nothing at all. A tour turns it on at launch, before any view is drawn.
enum Measure {
    nonisolated(unsafe) static var on = false
    /// Each name's views on screen, oldest first: while one screen fades into the next, both have a Back button.
    nonisolated(unsafe) static var seen: [String: [(id: UUID, rect: CGRect)]] = [:]
    /// The newest view of each name.
    static var frames: [String: CGRect] { seen.compactMapValues { $0.last?.rect } }
    static func set(_ name: String, _ id: UUID, _ r: CGRect) { if let i = seen[name]?.firstIndex(where: { $0.id == id }) { seen[name]![i].rect = r } else { seen[name, default: []].append((id, r)) } }
    static func gone(_ name: String, _ id: UUID) { seen[name]?.removeAll { $0.id == id }; if seen[name]?.isEmpty == true { seen[name] = nil } }
    static let space = "screen"   // the root view's own space: the interface's size, before a phone scales it

    /// Walks every screen with a panel or a top bar and checks that what should be centred is, and that gaps meant to match do,
    /// to within a point and a half of the interface's own size. Prints PASS or FAIL with the two numbers, and returns the failures.
    @MainActor static func audit(_ m: AppModel, wait: (Double) async -> Void, snap: (String) async -> Void, say: (String) -> Void) async -> Int {
        var bad = 0
        func check(_ ok: Bool, _ s: String) { say((ok ? "PASS " : "FAIL ") + s); if !ok { bad += 1 } }
        func n(_ x: CGFloat) -> String { String(format: "%.1f", x) }
        func even(_ what: String, _ a: CGFloat, _ b: CGFloat) { check(abs(a - b) <= 1.5, "\(what): \(n(a)) and \(n(b))") }
        func frame(_ k: String) -> CGRect? { let r = frames[k]; if r == nil { check(false, "\(k) is on screen to measure") }; return r }
        // The whole window, from a clear view behind everything that ignores the safe area, as the panels centred on it do
        func S() -> CGRect { frames["screen"] ?? .zero }
        func middle(_ k: String) { guard let r = frame(k) else { return }; even("\(k): space above and below", r.minY - S().minY, S().maxY - r.maxY) }
        func across(_ k: String) { guard let r = frame(k) else { return }; even("\(k): space left and right", r.minX - S().minX, S().maxX - r.maxX) }
        /// A panel under the top bar: as far from the bar as from the bottom of the screen.
        func underBar(_ k: String) { guard let r = frame(k), let b = frame("wallet") else { return }; even("\(k): space under the top bar and above the bottom", r.minY - b.maxY, S().maxY - r.maxY) }
        /// Back, the stars and the coins: one line through their middles.
        func oneLine(_ ks: [String]) { let ys = ks.compactMap { frame($0)?.midY }; guard ys.count == ks.count else { return }; check((ys.max()! - ys.min()!) <= 1, "\(ks.joined(separator: ", ")) on one line: \(ys.map(n).joined(separator: ", "))") }
        func open(_ s: Screen, _ t: Double = 2) async { m.go(s); await wait(t) }
        /// Back and the wallet, wherever they show: the same frame on every screen.
        var seenOn: [String: [(String, CGRect)]] = [:]
        func note(_ screen: String, _ ks: [String] = ["back", "wallet"]) { for k in ks { if let r = frame(k) { seenOn[k, default: []].append((screen, r)) } } }
        func sameEverywhere() { for (k, list) in seenOn.sorted(by: { $0.key < $1.key }) { guard let (s0, r0) = list.first else { continue }
            for (sc, r) in list.dropFirst() { let x = k == "wallet" ? (r.maxX, r0.maxX) : (r.minX, r0.minX), d = max(abs(x.0 - x.1), abs(r.minY - r0.minY), abs(r.height - r0.height)); /* the wallet keeps its right edge; it grows leftward with its numbers */ check(d <= 0.5, "\(k) on \(sc) where it is on \(s0): \(n(r.minX)),\(n(r.minY)) \(n(r.width))x\(n(r.height)) and \(n(r0.minX)),\(n(r0.minY)) \(n(r0.width))x\(n(r0.height))") } } }
        /// Until the countdown is over, however long the world takes to build.
        func racing() async { for _ in 0..<80 where !(m.screen == .race && m.game.phase == .racing) { await settle(0.25) }; check(m.game.phase == .racing, "the race starts") }
        // The game moves on drawn frames, and with the display asleep nothing is drawn: then the audit steps it itself. Never while frames are drawn, or two threads would step it at once
        final class Flag: @unchecked Sendable { var on = false }
        let drawn = Flag(); m.game.run { _ in drawn.on = true }; await wait(0.5); let pump = !drawn.on
        if pump { say("NOTE the display isn't drawing, so the audit steps the game itself") }
        func settle(_ t: Double) async { if !pump { await wait(t); return }; for _ in 0..<max(1, Int(t/0.05)) { await wait(0.05); for _ in 0..<3 { m.game.update(1/60) } } }
        await wait(0.5); say("SCREEN \(n(S().width)) x \(n(S().height))")

        await open(.home); await snap("audit-home"); note("home", ["wallet"])
        if m.compact, let l = frame("home-logo"), let b = frame("home-buttons"), let w = frame("wallet"), let r = frame("race-button") {
            even("home: logo and buttons as one block, space above and below", l.minY - S().minY, S().maxY - b.maxY); even("home: the wallet from the top and Race from the bottom", w.minY - S().minY, S().maxY - r.maxY)
        } else if let l = frame("home-logo"), let b = frame("home-buttons") { even("home: the logo's and the buttons' left edges", l.minX, b.minX) }

        await open(.garage); await snap("audit-garage"); oneLine(["back", "wallet"]); note("garage"); underBar("garage-panel")

        await open(.home); m.setSettings(true); await wait(1.2); await snap("audit-settings"); middle("settings-panel"); across("settings-panel")
        m.setControls(true); await wait(1.2); await snap("audit-controls"); middle("controls-panel"); across("controls-panel"); m.setControls(false); await wait(0.6)
        m.askReset(); await wait(1.2); await snap("audit-reset"); middle("reset-panel"); across("reset-panel"); m.cancelReset(); m.setSettings(false); await wait(0.6)

        await open(.free); await snap("audit-free"); across("free-panel"); note("free race", ["back"])
        m.openDrawing(); await wait(1.2); await snap("audit-drawing"); middle("draw-panel"); across("draw-panel"); m.closeDrawing(); await wait(0.8)

        m.go(.worlds); m.selectWorld(0); m.selectEvent(0); await wait(2); await snap("audit-worlds"); oneLine(["back", "wallet"]); note("worlds"); m.startEvent(); await racing()
        m.setPaused(true); await wait(1.2); await snap("audit-pause"); middle("pause-menu"); m.setPaused(false); await wait(0.5)
        m.game.run { $0.finishNow(place: 0) }; await settle(5); await snap("audit-results"); oneLine(["back", "wallet"]); note("results"); underBar("results-panel")
        m.unlock = Unlock(kind: .world, id: 2); await wait(1.5); await snap("audit-unlock"); middle("unlock-card"); m.unlock = nil; m.leaveRace(); await settle(2.5)

        await open(.free); m.freeTrack(nil); m.startFree(); await racing()
        m.game.run { $0.finishNow(stars: 0) }; await settle(5); await snap("audit-free-results"); middle("free-results-panel"); note("free race results", ["back"])
        m.leaveRace(); await settle(2.5); m.go(.home); await wait(1)
        sameEverywhere()
        say(bad == 0 ? "ALIGNED" : "\(bad) MISALIGNED")
        return bad
    }
}

/// The boost tank's ring at each level a player meets it, and while Boost is held in a drift: a race, the kart driven by hand.
enum TankTour {
    @MainActor static func run(_ m: AppModel, wait: (Double) async -> Void, snap: (String) async -> Void) async {
        m.go(.worlds); m.selectWorld(0); m.selectEvent(2); await wait(1.2); m.startEvent() // Time Trial: no rivals in the way
        for _ in 0..<60 where !(m.screen == .race && m.game.phase == .racing) { await wait(0.25) }
        m.game.press(.up); await wait(2.5)
        for (x, name) in [(Float(0), "empty"), (0.06, "small"), (0.5, "half"), (1, "full")] { m.game.run { $0.player.tank = x }; await wait(0.7); await snap("tank-\(name)") }
        m.game.run { $0.player.tank = 0.7 }; m.game.press(.left); m.game.press(.drift); await wait(0.9); m.game.press(.boost); await wait(0.35); await snap("tank-boost-in-drift")
        m.game.release(.boost); await wait(0.6); await snap("tank-drift-filling")
        m.game.releaseAll(); await wait(1.5)
        func cpu() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec)/1e6 }
        for round in 0..<4 { for (x, name) in [(Float(0.5), "half, still"), (1, "full, breathing")] { // the app's whole CPU time, so the ring's share is the difference
            m.game.run { $0.player.tank = x }; await wait(1); let c0 = cpu(); await wait(5); print(String(format: "RESULT tank cost, round %d, %@: %.1f%% of a core", round + 1, name, (cpu() - c0)/5*100)) } }
        m.leaveRace(); await wait(1.5)
    }
}

extension View {
    /// Records this view's frame for `Measure.audit`, when the tour has turned measuring on.
    @ViewBuilder func measured(_ name: String) -> some View { if Measure.on { modifier(Measured(name: name)) } else { self } }
    /// The root of the interface: the space the frames are measured in.
    @ViewBuilder func measureRoot() -> some View { if Measure.on { coordinateSpace(.named(Measure.space)) } else { self } }
}
/// A frame stays recorded while its view is on screen, and goes with it.
private struct Measured: ViewModifier { let name: String; @State private var me = UUID()
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Measure.space)) } action: { Measure.set(name, me, $0) }
            .onDisappear { Measure.gone(name, me) }
    }
}
