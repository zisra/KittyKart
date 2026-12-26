import CoreHaptics
import GameController
#if os(macOS)
import IOKit.pwr_mgt
#endif

/// Game controllers: steering, every menu, rumble, and the right button pictures.
/// Laid out as kart games are, so everything that's held has a finger of its own: the left thumb steers, the right thumb holds A to drive (B brakes),
/// the right index finger drifts and the left one boosts, on the trigger or the shoulder button, whichever it rests on.
/// Settings can put the pedals on the triggers instead, as realistic racers do: then A boosts, and B or a shoulder button drifts. X looks behind in both. The game follows whichever was used last, controller or keyboard.
final class Pad {
    enum Button: CaseIterable { case a, b, x, lb, rb, lt, rt, menu, up, down, left, right }
    private unowned let model: AppModel
    private var watching: [NSObjectProtocol] = [], current: GCController?, held: Set<Button> = [], repeats = 0, lastAwake = Date.distantPast
    private let queue = DispatchQueue(label: "rumble"); private var engine: CHHapticEngine?, motor: GCDeviceHaptics?   // both only touched on that queue

    /// `live` listens for real controllers. Tests leave it off and call `read` themselves.
    init(_ m: AppModel, live: Bool) {
        model = m; m.onPadLayout = { [weak self] in self?.symbols() }; m.game.onRumble = { [weak self] i, s, d in self?.rumble(i, s, d) }; guard live else { return }
        let n = NotificationCenter.default
        watching = [n.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] e in (e.object as? GCController).map { self?.attach($0) } }, n.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] e in (e.object as? GCController).map { self?.lose($0) } }]
        GCController.controllers().forEach(attach)
    }
    deinit { watching.forEach(NotificationCenter.default.removeObserver) }

    private func attach(_ c: GCController) {
        guard let g = c.extendedGamepad else { return }; c.handlerQueue = .main
        g.valueChangedHandler = { [weak self, weak c] g, _ in if let c { self?.read(g, from: c) } }
        if current == nil { use(c, g) }
    }
    private func use(_ c: GCController, _ g: GCExtendedGamepad) {
        current = c; model.padName = c.vendorName ?? "Controller"; let h = c.haptics; queue.async { self.engine = nil; self.motor = h }; symbols()
    }
    private func symbols() {
        guard let g = current?.extendedGamepad else { return }; let t = model.padTriggers
        // The controller's own names for its buttons, so a PlayStation one shows a cross and an Xbox one an A
        func s(_ e: GCControllerElement, _ other: String) -> String { e.sfSymbolsName ?? other }
        model.padSymbols = [.drive: t ? s(g.rightTrigger, "rt.rectangle.roundedtop") : s(g.buttonA, "a.circle"), .brake: t ? s(g.leftTrigger, "lt.rectangle.roundedtop") : s(g.buttonB, "b.circle"), .look: s(g.buttonX, "x.circle"), .steer: s(g.leftThumbstick, "l.joystick"), .drift: t ? s(g.leftShoulder, "lb.rectangle.roundedbottom") : s(g.rightTrigger, "rt.rectangle.roundedtop"), .boost: t ? s(g.buttonA, "a.circle") : s(g.leftTrigger, "lt.rectangle.roundedtop"), .prev: s(g.leftShoulder, "lb.rectangle.roundedbottom"), .next: s(g.rightShoulder, "rb.rectangle.roundedbottom"), .confirm: s(g.buttonA, "a.circle"), .back: s(g.buttonB, "b.circle"), .skip: s(g.buttonX, "x.circle"), .restart: s(g.buttonX, "x.circle"), .pause: s(g.buttonMenu, "line.3.horizontal.circle")]
    }
    func lose(_ c: GCController) {
        guard c === current else { return }; held = []; repeats += 1; model.game.axes(steer: 0, gas: 0); for k in [Key.up, .down, .boost, .drift, .look] { model.game.release(k) }
        let used = model.padActive; current = nil; model.padName = nil; model.padActive = false; if let o = GCController.controllers().first(where: { $0 !== c && $0.extendedGamepad != nil }) { use(o, o.extendedGamepad!) }
        if used { model.setPaused(true) }   // a flat battery shouldn't cost a race
    }

    private var racing: Bool { model.screen == .race && !model.paused && model.outcome == nil }
    private func driving(_ b: Button) -> Key? {
        if b == .x { return .look }
        if model.padTriggers { switch b { case .a: return .boost; case .b, .lb, .rb: return .drift; default: return nil } }   // the triggers themselves are read as pedals
        switch b { case .a: return .up; case .b: return .down; case .rt, .rb: return .drift; case .lt, .lb: return .boost; default: return nil }
    }
    /// What's still held when a pause ends carries on. Not the button that may have just closed the menu: B, or an A that boosts. An A that drives is welcome to drive off.
    var stillHeld: Set<Key> { Set(held.filter { $0 != .b && !($0 == .a && model.padTriggers) }.compactMap(driving)) }

    func read(_ g: GCExtendedGamepad, from c: GCController) {
        let x = g.leftThumbstick.xAxis.value, y = g.leftThumbstick.yAxis.value, dx = g.dpad.xAxis.value, dy = g.dpad.yAxis.value
        func curve(_ v: Float) -> Float { let a = clamp((abs(v) - 0.12)/0.82, 0, 1); return pow(a, 1.35)*(v < 0 ? -1 : 1) } // a small dead zone, then gentle near the middle
        let steer = abs(dx) > 0.5 ? (dx > 0 ? -1 : 1) : -curve(x)
        let gas = model.padTriggers ? clamp(g.rightTrigger.value*1.15 - 0.08, 0, 1) - clamp(g.leftTrigger.value*1.15 - 0.08, 0, 1) : 0 // as far as they're pulled
        var now: Set<Button> = []; func on(_ b: Button, _ v: Bool) { if v { now.insert(b) } }; func past(_ b: Button, _ v: Float) -> Bool { v > (held.contains(b) ? 0.35 : 0.6) }
        on(.a, g.buttonA.isPressed); on(.b, g.buttonB.isPressed); on(.x, g.buttonX.isPressed); on(.lb, g.leftShoulder.isPressed); on(.rb, g.rightShoulder.isPressed); on(.menu, g.buttonMenu.isPressed)
        func pulled(_ b: Button, _ v: Float) -> Bool { v > (held.contains(b) ? 0.15 : 0.3) }; on(.lt, pulled(.lt, g.leftTrigger.value)); on(.rt, pulled(.rt, g.rightTrigger.value)) // a trigger answers early in its pull, and doesn't flicker
        let flat = abs(x) > abs(y); on(.left, past(.left, max(-dx, flat ? -x : 0))); on(.right, past(.right, max(dx, flat ? x : 0))); on(.up, past(.up, max(dy, flat ? 0 : y))); on(.down, past(.down, max(-dy, flat ? 0 : -y)))
        let pressed = now.subtracting(held), let_go = held.subtracting(now); held = now
        if !pressed.isEmpty || abs(steer) > 0.1 {
            if c !== current { use(c, g) }; if !model.padActive { model.padActive = true }
            // macOS doesn't count a controller as someone using the Mac, so the screen would go to sleep mid-race
            #if os(macOS)
            if Date().timeIntervalSince(lastAwake) > 20 { lastAwake = Date(); var id = IOPMAssertionID(0); IOPMAssertionDeclareUserActivity("Playing with a controller" as CFString, kIOPMUserActiveLocal, &id) }
            #endif
        }
        model.game.axes(steer: steer, gas: gas)
        for b in let_go { if let k = driving(b), !held.contains(where: { driving($0) == k }) { model.game.release(k) } }
        for b in pressed { press(b) }
        if held.isDisjoint(with: [.up, .down, .left, .right]) { repeats += 1 }
    }
    private func press(_ b: Button) {
        if racing { switch b { case .menu: _ = model.key(.back, down: true); case .x where model.lesson != nil: _ = model.key(.confirm, down: true); default: if let k = driving(b) { _ = model.key(k, down: true) } }; return }
        switch b {
        case .a: _ = model.key(.confirm, down: true); case .b: _ = model.key(.back, down: true); case .menu: if model.paused { _ = model.key(.back, down: true) }
        case .x: if model.screen == .results { _ = model.key(.restart, down: true) }
        case .lb, .rb: _ = model.key(b == .lb ? .prev : .next, down: true)
        case .lt, .rt: break
        default: move(b)
        }
    }
    /// Holding a direction in a menu keeps moving, like a held arrow key.
    private func move(_ b: Button) {
        let k: Key = b == .up ? .up : b == .down ? .down : b == .left ? .left : .right; repeats += 1; let n = repeats; _ = model.key(k, down: true)
        func again(_ wait: Double) { DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in guard let self, self.repeats == n, self.held.contains(b), !self.racing else { return }; _ = self.model.key(k, down: true); again(0.14) } }; again(0.42)
    }

    private func rumble(_ strength: Float, _ sharp: Float, _ seconds: Double) {
        guard model.padActive else { return }
        queue.async { [weak self] in guard let self, let motor = self.motor else { return }
            if self.engine == nil { let e = motor.createEngine(withLocality: .default); e?.stoppedHandler = { [weak self] _ in self?.queue.async { self?.engine = nil } }; e?.resetHandler = { [weak self] in self?.queue.async { self?.engine = nil } }; try? e?.start(); self.engine = e }
            let e = CHHapticEvent(eventType: seconds < 0.07 ? .hapticTransient : .hapticContinuous, parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: clamp(strength, 0, 1)), CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)], relativeTime: 0, duration: seconds)
            if let p = try? CHHapticPattern(events: [e], parameters: []), let player = try? self.engine?.makePlayer(with: p) { try? player.start(atTime: CHHapticTimeImmediate) } }
    }
}
