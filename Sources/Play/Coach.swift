import Foundation

/// What the guided first race is asking for right now.
struct LessonCard: Equatable { enum Step: Int { case drive, drift, letGo, boost, trick, done }
    var step: Step, progress: Float = 0
    var number: Int { [0, 1, 1, 2, 3, 4][step.rawValue] }   // which of the four lessons this belongs to
    var title: String { ["Hold to drive", "Hold while turning to drift", "Now let go", "Hold to boost", "Press in the air to do a trick", "That's everything"][step.rawValue] }
    var detail: String { ["Steer with left and right.", "Steer into the bend to charge it faster. Hold until the sparks turn blue.", "The longer the drift, the longer the boost.", "Drifts, coins and slipstreams fill the tank.", "Try it on the next ramp.", "You're ready to race."][step.rawValue] }
}

/// Watches the player during the guided first race. Each step ends only when the player has done it.
final class Coach {
    private(set) var card = LessonCard(step: .drive); private var held: Float = 0, tricks = 0
    /// Returns false once the lesson is over.
    func update(_ k: Kart, _ t: Tally, _ dt: Float) -> Bool {
        func move(_ s: LessonCard.Step) { card = LessonCard(step: s); held = 0; tricks = t.tricks; if s == .boost { k.tank = max(k.tank, 0.6) } }
        func show(_ p: Float) { card.progress = (clamp(p, 0, 1)*20).rounded()/20 }   // in steps, so the interface isn't redrawn every frame
        switch card.step {
        case .drive: show(k.speed/24); if k.speed > 24 { move(.drift) }
        case .drift: show(k.driftDir == 0 ? 0 : k.driftTime/Drift.blue); if k.driftDir != 0 && k.driftTime > Drift.blue { move(.letGo) }
        case .letGo: show(1); if k.driftDir == 0 { move(k.boost > 0.2 ? .boost : .drift) }
        case .boost: if k.burning || k.waiting { held += dt } else if k.tank < 0.15 { k.tank = 0.4 }; show(held/0.8); if held > 0.8 { move(.trick) }
        case .trick: if t.tricks > tricks { move(.done) }
        case .done: held += dt; if held > 3 { return false }
        }
        return true
    }
}
