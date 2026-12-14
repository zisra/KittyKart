#if os(iOS)
import UIKit
import CoreHaptics

/// The race's touch controls. An invisible layer over the interface that only answers in the steering zone and on the buttons,
/// and only while racing, so every other touch reaches the SwiftUI interface underneath. `TouchControlsView` draws what it does.
final class TouchPad: UIView {
    weak var model: AppModel?
    var haptics: Haptics?
    var layout = TouchLayout()
    var live = false { didSet { if !live && oldValue { reset() } } }
    private var steering: UITouch?, base = CGPoint.zero, pressing: [UITouch: TouchLayout.Button] = [:]

    override init(frame: CGRect) { super.init(frame: frame); isMultipleTouchEnabled = true; backgroundColor = .clear }
    required init?(coder: NSCoder) { fatalError() }

    /// Drift carries on through a pause while the thumb stays on it, as a held key does.
    var stillHeld: Set<Key> { Set(pressing.values.compactMap { $0 == .drift ? .drift : nil }) }

    override func hitTest(_ p: CGPoint, with e: UIEvent?) -> UIView? {
        guard live, isUserInteractionEnabled else { return nil }
        return layout.steerZone.contains(p) || layout.button(at: p) != nil ? self : nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let m = model else { return }
        if m.keyboardActive { m.keyboardActive = false }; if m.padActive { m.padActive = false }   // touching the screen brings the touch controls back
        for t in touches { let p = t.location(in: self)
            if steering == nil, layout.steerZone.contains(p), layout.button(at: p) == nil { steering = t; base = p; steer(to: p) }
            else if let b = layout.button(at: p) { pressing[t] = b; press(b) }
        }
        show()
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { let p = t.location(in: self)
            if t === steering { steer(to: p) }
            // A thumb can roll from one button onto another, letting go of the first. Off every button, it keeps holding the one it's on.
            else if let was = pressing[t], let now = layout.button(at: p), now != was { pressing[t] = now; release(was, by: t); press(now) }
        }
        show()
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
    private func end(_ touches: Set<UITouch>) {
        for t in touches {
            if t === steering { steering = nil; model?.game.axes(steer: 0, gas: 0) }
            if let b = pressing.removeValue(forKey: t) { release(b, by: t) }
        }
        show()
    }
    /// Lets go of everything, for a pause or the end of a race.
    func reset() {
        steering = nil; for (t, b) in pressing { pressing[t] = nil; release(b, by: t) }; model?.game.axes(steer: 0, gas: 0); show()
    }

    private func steer(to p: CGPoint) { let s = layout.steer(base: base, at: p); base = s.base; model?.game.axes(steer: s.value, gas: 0) }
    private func keys(_ b: TouchLayout.Button) -> [Key] { switch b { case .drift: [.drift]; case .boost: [.boost, .up]; case .brake: [.down] } } // holding boost before GO revs the engine, for a rocket start
    private func press(_ b: TouchLayout.Button) { guard let m = model else { return }; for k in keys(b) { m.game.press(k) }; haptics?.button(b) }
    private func release(_ b: TouchLayout.Button, by t: UITouch) {
        guard let m = model, !pressing.values.contains(b) else { return }   // a second finger may still be on it
        for k in keys(b) { m.game.release(k) }
    }
    private func show() {
        guard let t = model?.touch else { return }
        let knob = steering.map { $0.location(in: self) }, b: CGPoint? = steering == nil ? nil : base, d = Set(pressing.values)
        if t.base != b { t.base = b }; if t.knob != knob { t.knob = knob }; if t.down != d { t.down = d }
    }
}

/// The iPhone's haptics, for when the touch controls are in use. A controller rumbles by itself, through `Pad`.
final class Haptics {
    private let queue = DispatchQueue(label: "haptics"), on = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    /// The player's Vibration setting. Read from the game's thread too; a stale read only means one buzz more or less.
    var enabled = true
    private var engine: CHHapticEngine?   // only touched on the queue
    private weak var model: AppModel?
    private var level = 0
    private let finish = UINotificationFeedbackGenerator()

    func attach(_ m: AppModel) {
        model = m; guard on else { return }
        let pad = m.game.onRumble
        // The game's rumble: boosts, drift charges, landings, bumps and hits. It comes from the render thread.
        m.game.onRumble = { [weak self, weak m] s, sharp, d in pad(s, sharp, d); if m?.touchActive == true { self?.play(s, sharp, d) } }
        // A drift starting is a small, crisp tick; the first race's finish line is a success.
        m.onHUDState = { [weak self, weak m] h in guard let self, m?.touchActive == true else { return }; let l = h.driftLevel; if l == 1 && self.level == 0 { self.play(0.45, 0.8, 0.03) }; self.level = l }
        m.onFinish = { [weak self] in self?.finished() }
        queue.async { self.start() }
    }
    func finished() { guard on, enabled, model?.touchActive == true else { return }; finish.notificationOccurred(.success) }
    func button(_ b: TouchLayout.Button) { if b == .boost { play(0.3, 0.5, 0.02) } }
    private func start() {
        guard engine == nil, let e = try? CHHapticEngine() else { return }
        e.playsHapticsOnly = true; e.isAutoShutdownEnabled = true
        e.stoppedHandler = { [weak self] _ in self?.queue.async { self?.engine = nil } }; e.resetHandler = { [weak self] in self?.queue.async { self?.engine = nil; self?.start() } }
        try? e.start(); engine = e
    }
    /// Phones get the controller's rumble a little softer, and without the steady buzz of grass, which would numb the hand.
    func play(_ strength: Float, _ sharp: Float, _ seconds: Double) {
        guard on, enabled, strength >= 0.3 else { return }
        queue.async { [weak self] in guard let self else { return }; if self.engine == nil { self.start() }
            let e = CHHapticEvent(eventType: seconds < 0.07 ? .hapticTransient : .hapticContinuous, parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: clamp(strength*0.85, 0, 1)), CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)], relativeTime: 0, duration: seconds)
            if let p = try? CHHapticPattern(events: [e], parameters: []), let player = try? self.engine?.makePlayer(with: p) { try? player.start(atTime: CHHapticTimeImmediate) } }
    }
}
#endif
