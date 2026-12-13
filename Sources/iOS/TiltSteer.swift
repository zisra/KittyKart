#if os(iOS)
import CoreMotion
import UIKit

/// Tilt steering: the phone turned like a wheel, read from gravity. The way it's held when a race starts or resumes counts as straight.
/// The sums are in `Tilt`, shared, so they're tested on the Mac too; this only reads the sensor and passes the steer to the game.
final class TiltSteer {
    weak var model: AppModel?
    /// +1 when turning the phone clockwise reads as a positive turn on this screen; which way round it is held decides it.
    var clockwise: () -> Double = { 1 }
    private let motion = CMMotionManager()
    private var straight: Double?, smoothed = 0.0, shown = 0.0
    var available: Bool { motion.isDeviceMotionAvailable }

    /// Reading while racing with tilt chosen; stopped otherwise, which also puts the steering back to straight.
    var live = false { didSet { guard live != oldValue else { return }; live ? start() : stop() } }
    /// The next reading counts as straight.
    func recentre() { straight = nil }

    private func start() {
        straight = nil; smoothed = 0
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1/60
        motion.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in if let d { self?.read(d) } }
    }
    private func stop() {
        motion.stopDeviceMotionUpdates(); smoothed = 0; shown = 0
        model?.game.axes(steer: 0, gas: 0); model?.touch.wheel = 0
    }
    private func read(_ d: CMDeviceMotion) {
        guard live, let m = model, let a = Tilt.angle(gx: d.gravity.x, gy: d.gravity.y) else { return }
        if straight == nil { straight = a }
        let v = Double(Tilt.steer(turn: Tilt.turn(a, from: straight!), sensitivity: m.touchPrefs.sensitivity, clockwise: clockwise()))
        smoothed += (v - smoothed)*0.5   // takes the shake out of a hand without feeling late
        m.game.axes(steer: Float(smoothed), gas: 0)
        if abs(smoothed - shown) > 0.03 || (smoothed == 0) != (shown == 0) { shown = smoothed; m.touch.wheel = shown } // the wheel on screen, without redrawing it every reading
    }
}
#endif
