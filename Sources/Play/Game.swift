import SceneKit

enum Key: Hashable { case up, down, left, right, drift, boost, confirm, back, restart, mute, prev, next, look }   // prev and next: the tab, page or world beside this one
/// How well the autopilot drives in tests: a beginner lifts off, a casual driver never boosts, an average one boosts but never drifts.
/// How drifting pays: the charge a drift needs for each burst, how long the bursts last, how fast it fills the tank,
/// and how much speed turning hard without drifting costs. One place, so the game, the dial and the lesson agree.
enum Drift {
    static let blue: Float = 0.75, pink: Float = 1.3       // charge (seconds, faster when steering into the bend) for the small and big burst
    static let small: Float = 0.8, big: Float = 1.5        // how long each burst lasts: long enough to feel the kick
    static let fill: Float = 0.2, fillStep: Float = 0.06   // tank per second while drifting, and extra per charge level
    static let out: Float = 0.3                            // how long full steering the other way takes to swap a drift to that side, without its burst: shorter only widens it
    static let rest: Float = 0.45                          // how long a drift lasts on a straight with the arrows let go
    static let lean: Float = 0.85                          // how much the arrows add to a drift's turn, or take away
    static let scrub: Float = 0.06                         // top speed lost turning hard without drifting: enough to make drifting worth it, not enough to feel sluggish
    static let turn: Float = 0.95                          // how sharply a drift turns steering in, before the arrows' own part, and the most it turns by itself
    /// How fast a drift turns, towards its own side. Arrows let go, it follows the road and no more, so it never carries you off down a straight;
    /// steering in tightens it, and steering out always beats it. `road` is how fast the road itself turns that way.
    static func rate(_ into: Float, road: Float) -> Float { let own = clamp(road, 0, turn); return mix(own, turn, clamp(into, 0, 1)) + lean*into }
    /// The steering that gives a drift this turn.
    static func steer(for rate: Float, road: Float) -> Float { let own = clamp(road, 0, turn); return clamp(rate > own ? (rate - own)/(turn - own + lean) : (rate - own)/lean, -1, 1) }
    static let push: (from: Float, to: Float) = (2, 5)     // top speed a drift adds while it's held through a bend, growing with its charge: a drift builds, though never like a boost (+14)
    static let kick: (small: Float, big: Float) = (3, 5)   // speed a burst adds at once as it starts, so letting go feels like a launch
}
/// The PIT: your front into the back corner of a kart ahead, going faster and pointing the same way, swings its tail out.
/// A fishtail, not a wreck: enough to get past, never enough to knock anyone out of a race. One place for all of it.
enum Pit {
    static let faster: Float = 1.5                          // how much faster the hitter has to be going: catching up is enough, no boost needed
    static let aligned: Float = 0.64                        // how parallel the two have to be: within about 50°
    static let corner: ClosedRange<Float> = 0.2...1.3       // where on the back it lands, from straight behind (radians): anywhere from about half a metre off the middle out past the corner. Square on, or a side-swipe, is just a bump
    static let time: Float = 0.6                            // how long the fishtail lasts, less for a driver who steers against it
    static let kept: Float = 0.85, cost: Float = 0.9        // speed the one hit keeps at once (the slide takes a little more), and what the hitter keeps
    static let calm: Float = 4                              // a kart just fishtailed can't be again for this long, so nobody is pinned
    static let into: Float = 0.25, angled: Float = 0.08     // steering into them this hard, or already pointed in this far (radians): brushing past is just a bump
    static let rivals: Float = 45                           // rivals can do it to you, but not more often than this, and never to each other
}
enum Pilot: CaseIterable { case beginner, casual, average, skilled }
enum Phase { case menu, countdown, racing, finished }
enum MenuShot: Equatable { case hero, garage, trail, flyby, reveal }
enum Gift: Int, CaseIterable { case turbo, shield, magnet, yarn }

struct Controls { var gas: Float = 0, steer: Float = 0, drift = false, boost = false, stick = false }   // steer: + is left

/// Everything the interface needs, sent to it about thirty times a second.
struct HUDState {
    struct Dot: Identifiable { let id: Int, x: Float, z: Float, isPlayer: Bool }
    var place = 0, field = 1, lap = 1, laps = 3, time: Float = 0, speed: Float = 0, tank: Float = 0, boosting = false, coins = 0, timeLeft: Float?
    var live = false   // the race is on: after GO, before the finish
    var tankPaused = false   // a drift is on but Boost is held, so the drift isn't filling the tank
    var shield: Float = 0, magnet: Float = 0, driftLevel = 0, charge: Float = 0, drafting = false, wrongWay = false, dots: [Dot] = [], order: [Int] = []
}
enum GameEvent { case count(Int), go, popup(String, String), lap(Int, final: Bool), coin(Int), hit, finished(Outcome, ghost: [Float]), paused, lesson(LessonCard?) }

final class Kart {
    let racer: Racer, model: KartModel   // every kart drives the same, whoever is in it and whatever it looks like
    var pos = V3.zero, heading: Float = 0, speed: Float = 0, steer: Float = 0, vy: Float = 0, grounded = true, air: Float = 0, trick: Float = 0, tricked = false
    var s: Float = 0, lateral: Float = 0, pitch: Float = 0, roll: Float = 0
    var boost: Float = 0, stun: Float = 0, shield: Float = 0, magnet: Float = 0, tank: Float = 0.3, burning = false
    var afterBurn: Float = 0   // the moment a boost carries on after Space is let go, paid from the tank as it runs
    var waiting = false        // boost held while a burst runs: the tank waits its turn, and doesn't fill either
    var driftDir: Float = 0, driftTime: Float = 0, slide: Float = 0, draft: Float = 0
    var driftOut: Float = 0, driftRest: Float = 0   // how long the drift has been steered hard against, and how long left to itself on a straight
    var flare: Float = 0        // a burst just let go: a moment of spark spray
    var chargeRate: Float = 0   // how fast the drift is charging right now: faster steering into the bend, none off the road
    var trickWant: Float = 0   // a Drift tap in the air, or just before take-off, still waiting to become a trick: a quick tap counts as much as a hold
    var hop = false   // in the air from the little hop into a drift: not a jump, so landing it earns nothing
    var fish: Float = 0, fishDir: Float = 0, pitCalm: Float = 0   // a fishtail from a PIT: time left, which way the nose swings (+ is left), and how long until another can land
    var finish: Float?, lane: Float = 0, laneTimer: Float = 0, skill: Float = 1, slot: Float = 0, nextBoost: Float = 6, cheer: Float = 0, sulk: Float = 0, gaze: Float = 0, wet: Float = 0, dry: Float = 0
    var wave: Float = 0, pout: Float = 0, lastS: Float = 0   // waving at someone just passed, pouting at being passed
    var knock = V3.zero, touched: Float = 0, squash: Float = 0, squashSpeed: Float = 0, fade: Float = 1, leaving = false   // bumps, springy landings, and fading out when right at the camera
    var forward: V3 { V3(sin(heading), 0, cos(heading)) }
    var driftLevel: Int { driftDir == 0 ? 0 : driftTime > Drift.pink ? 3 : driftTime > Drift.blue ? 2 : 1 }
    init(_ r: Racer, paint: Paint? = nil, trail: Trail = Trail.all[0], chassis: Chassis = Chassis.all[0]) { racer = r; model = KartModel(r, paint: paint, trail: trail, chassis: chassis) }
}
final class Pickup { let node: SCNNode, home: V3; var pos: V3, hidden: Float = 0, size: Float = 1; init(_ n: SCNNode, _ p: V3) { node = n; home = p; pos = p } }
final class YarnBall { let node = SCNNode(), owner: Kart; var s: Float, lat: Float, life: Float = 5
    init(_ k: Kart) { owner = k; s = k.s + 4; lat = k.lateral; YarnBall.build(node) }
    static func build(_ n: SCNNode) { put(n, orb(0.9), material(0xFF6F9C, .fur), .zero); for i in 0..<7 { put(n, hoop(0.87, 0.075), material(i % 2 == 0 ? 0xFFA6C4 : 0xF0507F, .fur), .zero, rot: V3(Float(i)*0.6, 0, Float(i)*1.1)) }; Toon.outline(n) } }

final class Game: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene(), rig = Rig()
    private(set) var world: World, karts: [Kart] = [], player: Kart, spec = EventSpec(world: 0, kind: .race), phase = Phase.menu, paused = false
    private(set) var raceTime: Float = 0, tally = Tally(), frames = 0, lapTimes: [Float] = []
    private var focus: Float = 0, applause: Float = 0, marks: Marks
    var fullTank = false, calm = false   // a Sandbox tool, and Reduce Motion
    /// Touch controls drive the kart forward by themselves once the race is on; the brake still slows it and reverses.
    var autoGas = false
    /// Steering assist, an option on touch screens: near the road's edge the kart is eased back on.
    var steerAssist = false
    var shot = MenuShot.hero, autopilot = false, pilot = Pilot.skilled
    /// Tests only: the skilled autopilot also holds boost through its drifts, besides boosting on the straights as it always does.
    var boostThrough = false
    var onHUD: (HUDState) -> Void = { _ in }, onEvent: (GameEvent) -> Void = { _ in }
    var onRumble: (_ strength: Float, _ sharpness: Float, _ seconds: Double) -> Void = { _, _, _ in }
    let sound: Sound?
    private var coach: Coach?, joy: Float = 0

    private let actors = SCNNode(), headlight = SCNNode(), streaks = SCNParticleSystem(), weather = SCNParticleSystem(), weatherNode = SCNNode(), confetti = SCNParticleSystem()
    private var coins: [Pickup] = [], yarn: [YarnBall] = []
    private(set) var gifts: [Pickup] = []   // readable, so a test can set the boxes aside
    private var ghost: KartModel?, ghostPath: [Float] = [], recording: [Float] = [], recordClock: Float = 0
    private var clock: Float = 0, count: Float = 0, last: TimeInterval = 0, hudClock: Float = 0, lap = 1, gasHeld: Float = 0, streak = 0, streakTime: Float = 0, shake: Float = 0, punch: Float = 0, sinceFinish: Float = 0
    private var behind = false   // looking back over the kart, for as long as it's held
    private var camHeading: Float = 0, camPos = V3(0, 10, 0), camLook = V3.zero, flyS: Float = 0, camReady = false, lastShot = MenuShot.hero, sweeping = false, lean: Float = 0, lookIn: Float = 0, dip: Float = 0, dipSpeed: Float = 0, scrape: Float = 0, buzz: Float = 0

    // Keys and commands arrive on the main thread, and the game runs on the render thread.
    private let lock = NSLock(); private var held = Set<Key>(), tapped = false, stick = V2.zero, queue: [(Game) -> Void] = []
    func press(_ k: Key) { lock.lock(); held.insert(k); if k == .drift { tapped = true }; lock.unlock() }   // a press is kept even if it's let go before the next frame
    func release(_ k: Key) { lock.lock(); held.remove(k); lock.unlock() }
    /// A controller's stick and triggers. Left is positive, like the keys.
    func axes(steer: Float, gas: Float) { lock.lock(); stick = V2(steer, gas); lock.unlock() }
    func releaseAll() { lock.lock(); held = []; lock.unlock() }
    func run(_ f: @escaping (Game) -> Void) { lock.lock(); queue.append(f); lock.unlock() }

    init(world w: World, racer: Racer, paint: Paint, trail: Trail, sound: Sound?) {
        world = w; self.sound = sound; player = Kart(racer, paint: paint, trail: trail); marks = Marks(w.theme, w.track)
        super.init()
        scene.rootNode.addChildNode(actors); scene.rootNode.addChildNode(rig.camera); scene.rootNode.addChildNode(rig.sun)
        let h = SCNLight(); h.type = .spot; h.color = rgb(0xFFEFD0); h.intensity = 0; h.spotInnerAngle = 20; h.spotOuterAngle = 70; h.attenuationStartDistance = 4; h.attenuationEndDistance = 55
        headlight.light = h; headlight.simdPosition = V3(0, 1.4, 2.4); headlight.simdEulerAngles = V3(-0.09, .pi, 0)
        streaks.particleImage = KartModel.dot; streaks.birthRate = 0; streaks.particleLifeSpan = 0.32; streaks.particleSize = 0.02; streaks.stretchFactor = 0.05; streaks.particleVelocity = 75; streaks.emittingDirection = SCNVector3(0,0,1); streaks.spreadingAngle = 2
        streaks.emitterShape = SCNTube(innerRadius: 3.6, outerRadius: 6.5, height: 0.2); streaks.birthLocation = .volume; streaks.blendMode = .additive; streaks.isLightingEnabled = false; streaks.isLocal = true; streaks.particleIntensity = 0.7
        let sn = SCNNode(); sn.simdPosition = V3(0,0,-16); sn.simdEulerAngles.x = 0; sn.addParticleSystem(streaks); rig.camera.addChildNode(sn)
        weatherNode.addParticleSystem(weather); scene.rootNode.addChildNode(weatherNode)
        enter(w); setPlayer(racer, paint, trail)
    }

    // MARK: Setting the stage

    private func enter(_ w: World) {
        world.root.removeFromParentNode(); world = w; scene.rootNode.addChildNode(w.root); marks.node.removeFromParentNode(); marks = Marks(w.theme, w.track); scene.rootNode.addChildNode(marks.node)
        scene.lightingEnvironment.contents = w.environment; scene.lightingEnvironment.intensity = CGFloat(w.theme.ambient); scene.background.contents = NSColor.black
        rig.apply(w.theme); headlight.light!.intensity = w.theme.id == 2 ? 1300 : 0; setWeather(w.theme); camReady = false
    }
    private func setWeather(_ t: Theme) {
        weather.reset(); weather.isLightingEnabled = false; weather.particleImage = KartModel.dot; weather.birthLocation = .volume; weather.emitterShape = SCNBox(width: 70, height: 26, length: 70, chamferRadius: 0); weather.spreadingAngle = 180
        weather.particleVelocityVariation = 1; weather.particleAngleVariation = 180; weather.particleAngularVelocity = 90; weather.warmupDuration = 4; weather.particleIntensity = 1; weather.particleColorVariation = SCNVector4(0.03, 0.2, 0, 0); weather.blendMode = .alpha
        let petal = drawImage(32, 32) { c in c.setFillColor(.white); c.addEllipse(in: CGRect(x: 9, y: 2, width: 14, height: 28)); c.fillPath() }
        let fade = CAKeyframeAnimation(); fade.values = [0, 1, 1, 0]; weather.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        func set(_ rate: CGFloat, _ life: CGFloat, _ size: CGFloat, _ color: Int, _ fall: SCNVector3, glow: Bool) { weather.birthRate = rate; weather.particleLifeSpan = life; weather.particleSize = size; weather.particleSizeVariation = size*0.5; weather.particleColor = rgb(color); weather.acceleration = fall; weather.particleVelocity = 1; weather.blendMode = glow ? .additive : .alpha }
        switch t.id {
        case 0: set(26, 6, 0.11, 0xFFD3E2, SCNVector3(0.4,-0.35,0.2), glow: false); weather.particleImage = petal
        case 1: set(40, 6, 0.05, 0xFFE0A8, SCNVector3(0.3,0.1,0), glow: true)
        case 2: set(60, 6, 0.1, 0xD8FF8A, SCNVector3(0,0.08,0), glow: true)
        case 3: set(420, 6, 0.09, 0xFFFFFF, SCNVector3(0.3,-0.9,0.2), glow: false)
        default: set(120, 6, 0.08, 0xFFC0F0, SCNVector3(0,0.15,0), glow: true)
        }
    }
    func show(_ w: World) { if w !== world { enter(w); park() } }
    /// Petals, snow or stardust for the karts to kick up.
    private func dress(_ m: KartModel) { m.setWake(world.theme) }
    private var paintID = 0
    func setPlayer(_ r: Racer, _ p: Paint, _ t: Trail, chassis c: Chassis = Chassis.all[0]) {
        paintID = p.id
        if r.id != player.racer.id || c.id != player.model.chassis.id || karts.isEmpty { player.model.root.removeFromParentNode(); player = Kart(r, paint: p, trail: t, chassis: c); karts = [player] }
        player.model.setPaint(p); player.model.setTrail(t)
        if phase == .menu { park(); player.cheer = 1 }
    }
    /// Puts the kart on show by the start line, for the menus.
    func park() {
        phase = .menu; paused = false; clearRace(); karts = [player]; actors.addChildNode(player.model.root); dress(player.model); player.model.root.addChildNode(headlight); reset(player, s: 15, lat: -2); sound?.engine(Sound.Drive())
    }
    private func clearRace() {
        actors.childNodes.forEach { $0.removeFromParentNode() }; coins = []; gifts = []; yarn = []; ghost = nil; recording = []; ghostPath = []; streaks.birthRate = 0; marks.clear(); applause = 0; streamers?.removeFromParentNode(); streamers = nil
    }
    private func reset(_ k: Kart, s: Float, lat: Float) {
        k.s = s; k.lateral = lat; k.pos = world.track.position(s, lateral: lat); k.heading = world.track.heading(s); k.speed = 0; k.steer = 0; k.vy = 0; k.grounded = true; k.air = 0; k.trick = 0; k.tricked = false
        k.boost = 0; k.stun = 0; k.shield = 0; k.magnet = 0; k.tank = 0.3; k.afterBurn = 0; k.driftDir = 0; k.driftTime = 0; k.driftOut = 0; k.driftRest = 0; k.hop = false; k.fish = 0; k.fishDir = 0; k.pitCalm = 0; k.slide = 0; k.draft = 0; k.finish = nil; k.lane = lat; k.laneTimer = 0; k.cheer = 0; k.sulk = 0; k.gaze = 0; k.wave = 0; k.pout = 0; k.lastS = s; k.wet = 0; k.knock = .zero; k.squash = 0; k.squashSpeed = 0; k.dry = 0; k.burning = false; k.waiting = false; k.nextBoost = .random(in: 5...12)
        k.model.sparks.birthRate = 0; k.model.trail.birthRate = 0; k.model.dust.birthRate = 0; k.model.wake.birthRate = 0; k.model.splash.birthRate = 0; pose(k, 1)
    }
    func start(_ e: EventSpec, on w: World, ghost g: [Float], teach: Bool = false) {
        coach = teach ? Coach() : nil; joy = 0
        if w !== world { enter(w) }
        spec = e; clearRace(); tally = Tally(); pits = []; rivalPit = 0; karts = [player]
        let pace = e.free?.rivals ?? .normal
        if e.kind == .race || (e.kind == .free && pace != .off) {
            var paints = Paint.all.map(\.id).filter { $0 != paintID }.shuffled()
            let rivals = Racer.all.filter { $0.id != player.racer.id }.shuffled(), base = e.kind == .free ? pace.skill + (w.theme.drawn ? 0 : FreeRace.trackSkill[w.theme.id]) : w.theme.rivalSkill
            for (i, r) in rivals.enumerated() { let k = Kart(r, paint: Paint.all[paints.removeFirst()], chassis: Chassis.all[Chassis.favorite[r.id]]); k.model.dissolvable(); k.skill = base + 0.018 - Float(i)*0.017; k.slot = [22, 2, -22, -38, -52][i] + (base - 1.02)*70; karts.insert(k, at: i) }
        }
        for (i, k) in karts.enumerated() { actors.addChildNode(k.model.root); dress(k.model); reset(k, s: -5 - Float(i)*4.2, lat: karts.count == 1 ? 0 : i % 2 == 0 ? -3.6 : 3.6) }
        player.model.root.addChildNode(headlight); buildPickups()
        if e.kind == .trial && g.count >= 8 { ghostPath = g; let m = KartModel(player.racer, chassis: player.model.chassis); m.setGhost(); ghost = m; actors.addChildNode(m.root) }
        camHeading = player.heading; camPos = player.pos - player.forward*16 + V3(0,9,0); camLook = player.pos
        phase = .countdown; count = 4.2; raceTime = 0; lap = 1; lapTimes = []; paused = false; gasHeld = 0; streak = 0; shake = 0; sinceFinish = 0; recordClock = 0
        sound?.music(w.theme, racing: true, fresh: true)
    }
    func setPaused(_ p: Bool) { guard phase == .countdown || phase == .racing else { return }; paused = p; actors.isPaused = p }

    static func coinNode() -> SCNNode {
        let n = SCNNode(), gold = material(0xFFC93E, .chrome); gold.roughness.contents = NSNumber(value: 0.25); gold.emission.contents = rgb(0xFF9A1E); gold.emission.intensity = 0.4
        let pale = material(0xFFE9A0, .chrome); pale.emission.contents = rgb(0xFFC04A); pale.emission.intensity = 0.6; edgeLight(gold, 0.35, .metal); edgeLight(pale, 0.35, .metal)
        put(n, rod(0.72, 0.13, 32), gold, .zero, rot: V3(.pi/2,0,0)); put(n, hoop(0.7, 0.09), pale, .zero, rot: V3(.pi/2,0,0))
        put(n, rod(0.4, 0.2, 32), gold, .zero, rot: V3(.pi/2,0,0)); for z: Float in [-0.09, 0.09] { put(n, hoop(0.42, 0.04), pale, V3(0,0,z), rot: V3(.pi/2,0,0)) }
        let one = n.flattenedClone(); Toon.outline(one); return one // one shape, outlined after it is flattened: flattening would turn the outline back into SceneKit's default-sized cylinder
    }
    static func giftNode(_ c: Int, _ ribbon: Int) -> SCNNode {
        let n = SCNNode(), b = material(c, .paint(0.2)), r = material(ribbon, .glow(0.5)); put(n, block(1.7,1.7,1.7,0.24), b, .zero); put(n, block(1.78,1.78,0.34,0.1), r, .zero); put(n, block(0.34,1.78,1.78,0.1), r, .zero)
        put(n, orb(0.22), r, V3(0,1.02,0)); for x: Float in [-1, 1] { put(n, hoop(0.3,0.11), r, V3(x*0.32,1.08,0), rot: V3(.pi/2,0,x*0.42)) }; Toon.outline(n); return n
    }
    private func buildPickups() {
        let t = world.track, rush = spec.kind == .rush, groups = rush ? 15 : 9; var g = SeededRNG(UInt64(spec.world*31 + 5))
        let proto = Game.coinNode()
        for k in 0..<groups {
            let s0 = t.length*(Float(k) + 0.6)/Float(groups), shape = Int(g.f(0, 3.99)), side: Float = g.f(0,1) < 0.5 ? -1 : 1, m = t.half - 2.8
            for i in 0..<5 {
                let u = Float(i)/4, lat: Float = [side*m*0.6, side*(u*2 - 1)*m*0.8, sin(u * .pi)*side*m*0.9, (i % 2 == 0 ? 1 : -1)*1.3 + side*2.5][shape], s = s0 + Float(i)*3.6; if s > t.length - 38 { continue } // keep the grid clear
                let n = proto.clone(); actors.addChildNode(n); coins.append(Pickup(n, t.position(s, lateral: lat, up: 1.15 + t.rampLift(s, lat))))
            }
        }
        if spec.kind != .trial { for (i, p) in t.gifts.enumerated() { let n = Game.giftNode([world.theme.accent, world.theme.accent2, 0x8C7BF0, 0x5FD0A8][i % 4], 0xFFF3C8); actors.addChildNode(n); gifts.append(Pickup(n, t.position(p.s, lateral: p.lat, up: 1.6))) } }
    }

    private(set) var pits: [(by: Int, on: Int)] = []   // every PIT this race, by racer
    private var rivalPit: Float = 0   // until a rival may PIT the player again
    var standings: [Kart] { karts.sorted { a, b in switch (a.finish, b.finish) { case let (x?, y?): x < y; case (_?, nil): true; case (nil, _?): false; default: a.s > b.s } } }

    // MARK: Loop

    /// The screen's width over its height. The hero and garage shots set the kart off to one side; a squarer screen (an iPad) sets it off less, so it isn't cut by the edge.
    private var aspect: Float = 1.6
    private var offCentre: Float { clamp((aspect - 1.0)/0.6, 0.6, 1) }   // 1 at 16:10 and wider, so the Mac and phones are as they were
    func renderer(_ r: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        let v = r.currentViewport; if v.height > 0 { aspect = Float(v.width/v.height) }
        frames += 1; let dt = last == 0 ? 1/60 : min(t - last, 0.1); last = t; SCNTransaction.animationDuration = 0
        KartModel.frame = Float(dt); let n = max(1, Int((dt*61).rounded(.up))); for _ in 0..<n { update(Float(dt)/Float(n)) }
    }
    func update(_ dt: Float) {
        lock.lock(); let keys = held, axes = stick, jobs = queue, tap = tapped; queue = []; tapped = false; lock.unlock(); behind = keys.contains(.look); if tap { player.trickWant = 0.3 }; jobs.forEach { $0(self) }
        if paused { return }
        clock += dt
        if phase == .menu { menuCamera(dt); joy = max(0, joy - dt); player.cheer = joy > 0 ? min(1, player.cheer + dt*4) : max(0, player.cheer - dt*0.8); pose(player, dt); finishFrame(dt); return }
        if phase == .countdown {
            let before = Int(ceil(count)); count -= dt; let now = Int(ceil(count)); gasHeld = keys.contains(.up) || axes.y > 0.5 ? gasHeld + dt : 0
            if now != before && now <= 3 {
                if now > 0 { emit(.count(now)); sound?.play(.beep) } else {
                    emit(.go); sound?.play(.go); phase = .racing
                    if gasHeld > 0.05 && gasHeld < 0.75 { player.boost = 1.3; tally.launches += 1; popup("Rocket start", "bolt.fill"); sound?.play(.boost) }
                }
            }
        } else { raceTime += dt }
        for k in karts {
            var c = Controls()
            if phase != .countdown {
                if k === player && phase == .racing && !autopilot {
                    c.gas = clamp((keys.contains(.up) || (autoGas && !keys.contains(.down)) ? 1 : 0) - (keys.contains(.down) ? 1 : 0) + axes.y, -1, 1); c.steer = clamp((keys.contains(.left) ? 1 : 0) - (keys.contains(.right) ? 1 : 0) + axes.x, -1, 1); c.stick = axes.x != 0; c.drift = keys.contains(.drift); c.boost = keys.contains(.boost)
                    if steerAssist { assist(k, &c, dt) }
                } else { c = think(k, dt) }
            }
            drive(k, c, dt); collect(k, dt)
            if spec.kind != .rush && k.finish == nil && k.s >= world.track.length*Float(spec.laps) { k.finish = raceTime; if k === player { finish() } }
        }
        if spec.kind == .rush && phase == .racing && raceTime >= EventSpec.rushSeconds - 16 { sound?.hurry() }
        if spec.kind == .rush && phase == .racing && raceTime >= EventSpec.rushSeconds { player.finish = raceTime; finish() }
        if fullTank { player.tank = 1 }
        bump(dt); rollYarn(dt); record(dt)
        if let c = coach { let was = c.card; if phase == .finished || !c.update(player, tally, dt) { endLesson() } else if c.card != was { if c.card.number != was.number { sound?.play(.star) }; emit(.lesson(c.card)) } }
        // After the flag, pickups shrink out of the way of the finish camera.
        func clear(_ p: V3) -> Float { phase == .finished ? clamp((simd_distance(p, rig.camera.simdPosition) - 11)/5, 0.01, 1) : 1 }
        // Coins sway to and fro, always showing their face: spinning right round, a far one thinned to a sliver twice a turn and seemed to blink. One coming back grows in, like a gift.
        let eye = rig.camera.simdPosition
        for (i, p) in coins.enumerated() { let was = p.hidden; p.hidden = max(0, p.hidden - dt); if p.hidden > 0 { if !p.node.isHidden { p.node.isHidden = true }; p.pos = p.home; continue }
            if was > 0 { p.node.isHidden = false; p.size = 0.01 }; let want = clear(p.pos)
            p.size = abs(want - p.size) < 0.005 ? want : p.size + (want - p.size)*ease(8, dt)
            p.node.simdTransform = simd_float4x4(translation: p.pos, yaw: atan2(eye.x - p.pos.x, eye.z - p.pos.z) + 0.85*sin(clock*2.6 + Float(i)*0.3), scale: p.size) } // set in one go: cheaper than position, turn and size apart
        for (i, p) in gifts.enumerated() { let was = p.hidden; p.hidden = max(0, p.hidden - dt); p.node.isHidden = p.hidden > 0; if was > 0 && p.hidden == 0 { p.node.simdScale = V3(repeating: 0.01) }; p.node.simdScale += (V3(repeating: clear(p.home)) - p.node.simdScale)*ease(8, dt); p.node.simdPosition = p.home + V3(0, sin(clock*2.2 + Float(i))*0.25, 0); p.node.simdEulerAngles = V3(sin(clock + Float(i))*0.15, clock*1.1 + Float(i), 0) }
        streakTime -= dt; if streakTime <= 0 { streak = 0 }
        overtakes(dt); karts.forEach { pose($0, dt) }; chaseCamera(dt); finishFrame(dt)
        let now = clamp(Int(floor(player.s/world.track.length)) + 1, 1, spec.laps)
        if now > lap && phase == .racing { lapTimes.append(raceTime - lapTimes.reduce(0, +)); lap = now; if spec.kind != .rush { emit(.lap(now, final: now == spec.laps)); sound?.play(.lap); if now == spec.laps { sound?.hurry() } } }
        hudClock += dt; if hudClock >= 1/30 { hudClock = hudClock > 2/30 ? 0 : hudClock - 1/30; sendHUD() } // evenly: keep the remainder, so updates don't alternate between short and long gaps
        scrape = max(0, scrape - dt*8); sound?.engine(Sound.Drive(speed: phase == .racing ? abs(player.speed) : phase == .countdown ? min(17, gasHeld*24) : -1, drift: player.grounded ? player.driftLevel : 0, boost: player.boost > 0, air: !player.grounded && player.air > 0.1, rough: player.grounded && abs(player.lateral) > world.track.half + 0.9, scrape: scrape, kart: player.model.chassis.id), near: showpiece())
    }
    /// How close the player is to this world's showpiece, from 0 to 1.
    private func showpiece() -> Float { let L = world.track.length, (a, b) = [(0.89, 0.92), (0.51, 0.56), (0.478, 0.565), (0.456, 0.508), (0.22, 0.27)][world.theme.id] as (Float, Float), u = player.s/L - floor(player.s/L); return 1 - smooth(0, 0.02, max(a - u, u - b)) }
    private func finishFrame(_ dt: Float) {
        // The scenery steps back as you speed up, and comes forward again in menus and after the finish
        let want: Float = phase == .racing && !paused ? smooth(8, 36, abs(player.speed))*0.7 + (player.boost > 0 ? 0.3 : 0) : 0; focus += (want - focus)*ease(1.6, dt)
        applause = max(0, applause - dt*0.45); marks.tick(clock)
        var st = Stage(); let L = world.track.length; st.player = player.pos; st.s = player.s; st.lead = karts.map(\.s).max() ?? 0; st.racing = phase != .menu; st.fresh = phase == .countdown; st.cheer = applause; st.dt = dt; st.calm = calm
        if spec.kind == .rush { st.progress = clamp(raceTime/EventSpec.rushSeconds, 0, 1); st.finalLap = smooth(0.7, 0.85, st.progress) } else { let l = player.s/L; st.progress = clamp(l/Float(spec.laps), 0, 1); st.finalLap = clamp((l - Float(spec.laps - 1))*5, 0, 1) }
        world.update(time: clock, camera: rig.camera.simdPosition, focus: focus, stage: st); if let p = world.life.splashed { world.life.splashed = nil; let to = p - rig.camera.simdPosition, d = simd_length(to); if d < 160 { sound?.play(.splash, vol: 0.55*min(1, (160 - d)/80), pan: 0.7*simd_dot(to/d, rig.camera.simdWorldRight)) } } // the whale's belly-flop, heard from where you are if world.theme.dusk != nil { rig.evening(world.theme, world.life.mood) }
        weatherNode.simdPosition = rig.camera.simdPosition + rig.camera.simdWorldFront*24 + V3(0,3,0)
    }
    func endLesson() { if coach != nil { coach = nil; emit(.lesson(nil)) } }
    /// Something new in the garage: confetti, and the racer is delighted.
    func celebrate() { guard phase == .menu else { return }; joy = 2.6; shot = .reveal; if !calm { party(behind: true) }; sound?.voice(player.racer, happy: true) }
    private func emit(_ e: GameEvent) { let f = onEvent; DispatchQueue.main.async { f(e) } }
    private func popup(_ t: String, _ symbol: String) { emit(.popup(t, symbol)) }
    private func sendHUD() {
        var h = HUDState(); let order = standings
        h.live = phase == .racing; h.place = order.firstIndex { $0 === player }!; h.field = karts.count; h.lap = lap; h.laps = spec.laps; h.time = player.finish ?? raceTime; h.speed = abs(player.speed)*3.1; h.tank = player.tank; h.boosting = player.boost > 0; h.tankPaused = player.driftDir != 0 && (player.burning || player.waiting || player.afterBurn > 0); h.coins = tally.coins
        if spec.kind == .rush { h.timeLeft = max(0, EventSpec.rushSeconds - raceTime) }
        h.shield = player.shield/8; h.magnet = player.magnet/8; h.driftLevel = player.driftLevel; h.charge = player.driftDir == 0 ? 0 : min(1, player.driftTime/Drift.pink); h.drafting = player.draft > 0.35
        h.wrongWay = phase == .racing && player.speed > 3 && simd_dot(player.forward, world.track.tangent(player.s)) < -0.35
        h.dots = karts.map { .init(id: $0.racer.id, x: $0.pos.x, z: $0.pos.z, isPlayer: $0 === player) }; h.order = order.map(\.racer.id)
        let f = onHUD; DispatchQueue.main.async { f(h) }
    }
    private func finish() {
        phase = .finished; sinceFinish = 0; player.magnet = 0; let order = standings, place = order.firstIndex { $0 === player }!
        if spec.kind != .race || place < 3 { party() }
        // Rivals still on track get an estimated time, so the table is complete.
        let rows = order.map { k in (racer: k.racer.id, time: k.finish ?? (spec.kind == .race ? raceTime + max(0.2, (world.track.length*Float(spec.laps) - k.s)/37) : nil)) }
        var o = Outcome(spec: spec, place: spec.kind == .race ? place : nil, time: spec.kind == .rush ? nil : player.finish, tally: tally, rows: rows); o.laps = lapTimes + [(player.finish ?? raceTime) - lapTimes.reduce(0, +)]
        emit(.finished(o, ghost: recording)); sound?.settle(); sound?.play(.win); sound?.voice(player.racer, happy: pleased(player)); sendHUD()
    }
    // MARK: Sandbox tools

    /// Moves everyone on by whole laps, so nobody changes place on the road.
    func skipToLastLap() {
        guard phase == .racing, spec.kind != .rush else { return }; let done = max(0, Int(floor(player.s/world.track.length))), n = Float(spec.laps - 1 - done); guard n > 0 else { return }
        for k in karts where k.finish == nil { k.s += n*world.track.length }
    }
    func finishNow(place: Int) {
        guard phase == .racing else { return }; let rivals = standings.filter { $0 !== player }
        for (i, k) in rivals.enumerated() { k.finish = i < place ? raceTime - 0.6*Float(place - i) : raceTime + 0.8*Float(i - place + 1) }; player.finish = raceTime; finish()
    }
    /// For the tours: the race clock jumps ahead, to show the last seconds of a Coin Rush.
    func jumpClock(to t: Float) { guard phase == .racing else { return }; raceTime = t }
    func finishNow(stars n: Int) {
        guard phase == .racing else { return }
        if spec.kind == .rush { tally.coins = n == 0 ? 5 : EventSpec.rushGoals[spec.world][n-1] } else { raceTime = n == 0 ? EventSpec.trialTimes[spec.world][0] + 9 : EventSpec.trialTimes[spec.world][n-1] - 0.5 }
        player.finish = raceTime; finish()
    }
    /// The confetti in the air. It hangs on the kart, so it has to go with the race: left there, it would burst again as the next one starts.
    private var streamers: SCNNode?
    private func party(behind: Bool = false) {
        confetti.particleImage = drawImage(16, 24) { $0.setFillColor(.white); $0.fill(CGRect(x: 2, y: 2, width: 12, height: 20)) }
        confetti.birthRate = 260; confetti.emissionDuration = 1.2; confetti.loops = false; confetti.particleLifeSpan = 5; confetti.particleSize = 0.16; confetti.particleVelocity = 13; confetti.particleVelocityVariation = 6; confetti.spreadingAngle = 60; confetti.emittingDirection = SCNVector3(0,1,0)
        confetti.acceleration = SCNVector3(0,-5,0); confetti.dampingFactor = 0.8; confetti.particleAngleVariation = 360; confetti.particleAngularVelocity = 320; confetti.particleAngularVelocityVariation = 200; confetti.particleColor = rgb(0xFF6F9C); confetti.particleColorVariation = SCNVector4(1, 0.15, 0, 0); confetti.isLightingEnabled = false; confetti.blendMode = .alpha; if behind { confetti.birthRate = 170; confetti.particleSize = 0.12 }
        streamers?.removeFromParentNode(); let n = SCNNode(); streamers = n; n.addParticleSystem(confetti); n.simdPosition = behind ? V3(0,1.5,-4.5) : V3(0,1,0); player.model.root.addChildNode(n); n.runAction(.sequence([.wait(duration: 7), .removeFromParentNode()]))
    }
    private func record(_ dt: Float) {
        guard spec.kind == .trial, phase == .racing else { return }
        recordClock += dt; if recordClock >= 0.1 { recordClock -= 0.1; recording += [player.pos.x, player.pos.y, player.pos.z, player.heading + player.slide] }
        guard let ghost else { return }
        let f = raceTime*10, i = Int(f), n = ghostPath.count/4; guard i + 1 < n else { ghost.root.isHidden = true; return }
        let u = f - Float(i), a = i*4, b = a + 4; ghost.root.simdPosition = mix(V3(ghostPath[a],ghostPath[a+1],ghostPath[a+2]), V3(ghostPath[b],ghostPath[b+1],ghostPath[b+2]), u); ghost.root.simdEulerAngles.y = ghostPath[a+3] + wrapAngle(ghostPath[b+3] - ghostPath[a+3])*u
        ghost.animate(speed: 30, steer: 0, time: clock, dt: dt, boosting: false, cheer: 0)
    }

    // MARK: Driving

    private func think(_ k: Kart, _ dt: Float) -> Controls {
        let t = world.track, ahead = t.bend(k.s + 16 + k.speed*0.35)
        k.laneTimer -= dt; if k.laneTimer <= 0 { k.laneTimer = .random(in: 1.4...3.2); k.lane = .random(in: -1...1)*(t.half - 3.2) }
        let inside = clamp(-ahead*260, -1, 1)*(t.half - 3.4); var line = mix(k.lane, inside, min(1, abs(ahead)*55))
        for r in t.ramps where k !== player || autopilot { var d = (r.s - k.s).truncatingRemainder(dividingBy: t.length); if d < 0 { d += t.length }; if d < 30 && abs(line - r.lat) < Track.rampHalf + 1.6 { line = r.lat } } // ramps: square on, never half on
        if phase == .finished { // a finished kart cruises along the edge; everyone steers round anyone close ahead
            if k.finish != nil { line = t.half - 2.4 }
            for o in karts where o !== k { let ds = o.s - k.s, dl = o.lateral - line; if ds > 0 && ds < 14 && abs(dl) < 3 { line = clamp(o.lateral - (dl > 0 ? 3.2 : -3.2), -(t.half - 2), t.half - 2) } }
        }
        let look = t.position(k.s + 8 + k.speed*0.36, lateral: line) - k.pos
        let diff = wrapAngle(atan2(look.x, look.z) - k.heading)
        var c = Controls(gas: k.skill, steer: clamp(diff*2.8, -1, 1)); k.nextBoost -= dt
        if k === player && pilot != .skilled { c.gas = pilot == .beginner ? 0.9 : 1; c.boost = pilot == .average && phase == .racing && k.tank > (k.burning ? 0.01 : 0.5) && abs(ahead) < 0.012 }
        else if k === player { c.gas = 1; c.boost = phase == .racing && k.tank > (k.burning ? 0.01 : 0.3) && (abs(ahead) < 0.012 || (boostThrough && k.driftDir != 0)); /* once boosting, it holds on, as a person would, rather than flicking Space */ c.drift = phase == .racing && abs(ahead) > 0.011 && abs(diff) > 0.1 && k.speed > 20; if k.driftDir != 0 { c.drift = abs(ahead) > 0.005 && c.steer*k.driftDir > -0.85 } /* into a bend, and through all of it while it still bends that way */; if phase == .finished { c.gas = 0.5; c.boost = false; c.drift = false } }
        else {
            c.gas += (expert ? 0 : adapt(k)) - (coach == nil ? 0 : 0.05) // easier company while learning
            if phase == .finished && k.finish != nil { c.gas = 0.5; return c } // done, and in no hurry
            if k.nextBoost < 0 && abs(ahead) < 0.01 && (expert || k.s - player.s < k.slot + 12) { k.nextBoost = .random(in: 9...16); k.boost = 1.1 }
        }
        return c
    }
    /// On Expert nobody waits for you or chases you: everyone simply drives their own race.
    private var expert: Bool { spec.free?.rivals == .expert }
    /// Keeps races close. Each rival has a slot, a distance ahead of or behind the player it is happy with.
    /// Past its slot it eases off, so a struggling player always has someone to overtake. Far behind, it pushes, but
    /// only as far as the player's bumper: from there it has to pass on its own skill, so a lead is never stolen.
    private func adapt(_ k: Kart) -> Float {
        let lead = k.s - player.s, bumper = min(k.slot, -8)
        if lead > k.slot { return -0.34*clamp((lead - k.slot)/80, 0, 1) }
        if lead < bumper { let d = bumper - lead; return 0.1*clamp(d/50, 0, 1) + 0.16*clamp((d - 50)/130, 0, 1) }
        return 0
    }
    /// Eases the kart back towards the road as it heads for the edge, more the closer it gets, and less in a drift, which may run wide on purpose.
    /// It looks a moment ahead, so it starts before the kart is there. It only ever helps: steering further in than it would is left alone.
    func assist(_ k: Kart, _ c: inout Controls, _ dt: Float) {
        let t = world.track, inner = t.half - 3.2, rate = dt > 0 ? (k.lateral - assistLat)/dt : 0; assistLat = k.lateral
        let ahead = k.lateral + clamp(rate, -30, 30)*0.45, out = max(abs(k.lateral), abs(ahead))
        guard k.grounded, k.speed > 8, out > inner, abs(k.lateral) > 1 else { return }
        func angle(to lat: Float) -> Float { let look = t.position(k.s + 8 + k.speed*0.3, lateral: lat) - k.pos; return wrapAngle(atan2(look.x, look.z) - k.heading) }
        let want = clamp(angle(to: clamp(k.lateral, -(inner - 1.5), inner - 1.5))*2.8, -1, 1), inward: Float = angle(to: 0) >= angle(to: k.lateral) ? 1 : -1 // unclamped, so a kart pointing well off still knows which way is in
        guard (c.steer - want)*inward < 0 else { return }
        c.steer = mix(c.steer, want, smooth(inner, t.half - 0.3, out)*(k.driftDir != 0 ? 0.5 : 0.95))
    }
    private var assistLat: Float = 0
    private func drive(_ k: Kart, _ c: Controls, _ dt: Float) {
        let t = world.track, mine = k === player
        k.boost = max(0, k.boost - dt); k.stun = max(0, k.stun - dt); k.shield = max(0, k.shield - dt); k.magnet = max(0, k.magnet - dt)
        let riding = k.boost > 0.14 // a burst from a drift, a trick, a pad or a jump is running: holding boost waits for it to run out instead of burning the tank for nothing, then takes over without a gap
        k.burning = c.boost && !riding && k.tank > 0.14*0.46 && k.stun <= 0 && k.speed > 3 // only with enough left to pay for the boost's last moment too
        k.waiting = c.boost && riding
        if !k.burning && k.afterBurn > 0 { let d = min(dt, k.afterBurn); k.afterBurn -= d; k.tank = max(0, k.tank - d*0.46) } // the boost's last moment is paid for too, so tapping Space costs what holding it does
        if k.burning { if k.boost <= 0 && mine { sound?.play(.boost); onRumble(0.55, 0.2, 0.22) }; k.tank = max(0, k.tank - dt*0.46); k.afterBurn = 0.14; k.boost = max(k.boost, 0.14); if mine { tally.boost += dt } }
        let offroad = k.grounded && abs(k.lateral) > t.half + 0.9 && k.boost <= 0 && k.shield <= 0
        var top: Float = 38; if offroad { top *= 0.52 }
        if k.grounded && k.driftDir == 0 { top *= 1 - Drift.scrub*smooth(0.45, 1, abs(k.steer))*smooth(22, 36, k.speed) } // turning hard without drifting scrubs a little speed; a drift keeps it
        if k.boost > 0 { top += 14 } else if k.driftDir != 0 && k.grounded { top += (Drift.push.from + (Drift.push.to - Drift.push.from)*clamp(k.driftTime/Drift.pink, 0, 1))*smooth(0.004, 0.012, abs(t.bend(k.s))) } // never both: a boost outruns the push. Only in a bend: wiggling down a straight in drifts gains nothing
        if k.draft > 0.35 { top += 3.5 }
        if k.fish > 0 { // the tail swings out and the kart is knocked off its line; steering against the swing catches it sooner
            let catching = clamp(-c.steer*k.fishDir, 0, 1); k.heading += k.fishDir*0.9*(k.fish/Pit.time)*dt; k.speed -= k.speed*0.3*dt; k.fish = max(0, k.fish - dt*(1 + 1.5*catching)) }
        k.pitCalm = max(0, k.pitCalm - dt)
        if k.stun > 0 { k.speed -= k.speed*2.4*dt; k.driftDir = 0; k.driftTime = 0 }
        else if c.gas > 0 || k.boost > 0 { let goal = top*(k.boost > 0 ? max(c.gas, 1) : c.gas); if k.speed < goal { k.speed = min(goal, k.speed + (k.boost > 0 ? 55 : 19*(1.15 - 0.6*k.speed/goal))*dt) } else { k.speed = max(goal, k.speed - (offroad ? 36 : 17)*dt) } }
        else if c.gas < 0 { k.speed = max(-10, k.speed + 46*c.gas*dt) } else { k.speed -= clamp(k.speed, -13*dt, 13*dt) }

        k.steer += (c.steer - k.steer)*ease(c.stick ? 18 : abs(c.steer) < abs(k.steer) || c.steer*k.steer < 0 ? 16 : 9, dt) // smooth into a turn, quick to straighten up
        let road = t.bend(k.s)*k.speed, curve = max(t.bend(k.s)*k.driftDir, t.bend(k.s + 14)*k.driftDir), bendy = smooth(0.01, 0.018, curve) // how fast the road turns here, how much it bends the way the drift does, here or just ahead, and whether that is a real bend or only a gentle curve
        if k.grounded {
            if k.driftDir == 0 && c.drift && abs(c.steer) > 0.3 && k.speed > 15 && k.stun <= 0 && k.fish <= 0 { k.driftDir = c.steer > 0 ? 1 : -1; k.driftTime = 0; k.driftOut = 0; k.driftRest = 0; if mine { k.vy = 3.4; k.grounded = false; k.pos.y += 0.05; k.air = 0; k.tricked = true; k.hop = true } } // a little hop, not a jump: no trick spin, and nothing for landing it, even where the road falls away beneath it
            if k.driftDir != 0 {
                let was = k.driftLevel, into = clamp(k.steer*k.driftDir, -1, 1); k.chargeRate = (into >= 0 ? mix(bendy, 1, smooth(0.5, 0.95, into))*(1 + 0.6*into) : bendy*max(0, 1 + 2*into))*(abs(k.lateral) > t.half + 0.9 ? 0 : 1); k.driftTime += dt*k.chargeRate /* steering into the bend charges faster; steering out widens it but charges slower, and not at all past halfway, and where the road doesn't bend its way only a hard turn charges it, so wiggling down a straight earns nothing; off the road, nothing either */; if !k.burning && !k.waiting && k.afterBurn <= 0 { k.tank = min(1, k.tank + dt*(Drift.fill + Drift.fillStep*Float(was))*smooth(0, 0.35, k.driftTime)) } /* fills as the drift builds, but not while boosting, so the two can't run on each other */; if mine { tally.drift += dt; if k.driftLevel > was { sound?.play(.charge); onRumble(0.4, 0.9, 0.04) } }
                k.driftOut = c.steer*k.driftDir < -0.85 ? k.driftOut + dt : 0; k.driftRest = abs(c.steer) < 0.1 && curve < 0.004 ? k.driftRest + dt : 0
                let swap = k.driftOut > Drift.out // steered hard the other way: this drift lets go, and the next one follows the arrow
                if !c.drift || swap || k.driftRest > Drift.rest || k.speed < 12 { if !swap && k.speed >= 12 && k.driftTime > Drift.blue { let big = k.driftTime > Drift.pink; k.boost = max(k.boost, big ? Drift.big : Drift.small); k.speed = min(k.speed + (big ? Drift.kick.big : Drift.kick.small), 52); k.flare = big ? 0.3 : 0.2; if mine { sound?.play(.boost); onRumble(big ? 0.75 : 0.55, 0.35, 0.18); shake = max(shake, big ? 0.22 : 0.14); punch = big ? 1 : 0.7 } }; k.driftDir = 0; k.driftTime = 0 }
            }
        } else if (c.drift || k.trickWant > 0) && !k.tricked && k.air > 0.16 { k.trickWant = 0; k.tricked = true; k.trick = 0.5; if mine { sound?.play(.trick) } }
        let turn = (k.driftDir != 0 ? k.driftDir*Drift.rate(k.steer*k.driftDir, road: road*k.driftDir) : k.steer*1.5)*(k.grounded ? 1 : 0.45)
        if k.stun <= 0 { k.heading += turn*clamp(k.speed/12, -1, 1)*dt }
        k.slide += (k.driftDir*(0.42 + 0.14*k.steer*k.driftDir) - k.slide)*ease(8, dt); k.trick = max(0, k.trick - dt); k.trickWant = max(0, k.trickWant - dt); k.pos += (k.forward*k.speed + k.knock)*dt; k.knock -= k.knock*ease(5, dt); k.touched = max(0, k.touched - dt); contain(k, dt)
        if mine && phase == .racing { if offroad { shake = max(shake, 0.13*min(1, abs(k.speed)/18)) }; buzz -= dt; if buzz <= 0, abs(k.speed) > 6, offroad || scrape > 0 { buzz = 0.11; onRumble(offroad ? 0.28 : 0.4, offroad ? 0.1 : 0.7, 0.12) } }

        // Height: hug the road, fly off ramps and crests, land with a bump
        if k.grounded { let n = t.rampNudge(k.s, k.lateral); if n != 0 { k.pos += Track.right(t.tangent(k.s))*n*dt; contain(k, 0) } }
        let g = t.support(k.s, k.lateral), before = k.pos.y
        if k.grounded {
            if k.pos.y - g > 0.45 { k.grounded = false; k.air = 0; k.tricked = false; k.vy = clamp(k.vy, 0, 13) }
            else { k.pos.y = g; k.vy = dt > 0 ? (g - before)/dt : 0 }
        }
        if !k.grounded {
            k.air += dt; k.vy -= 27*dt; k.pos.y += k.vy*dt
            if k.pos.y <= g { k.pos.y = g; k.grounded = true; let hit = clamp(-k.vy, 0, 16); k.squashSpeed -= hit*0.24; if mine { dipSpeed -= hit*0.16; if hit > 3 { onRumble(hit/16*0.8, 0.3, 0.1) } }
                if k.air > 0.35 && !k.hop { k.tank = min(1, k.tank + 0.1); if k.air > 0.5 { k.boost = max(k.boost, 0.5) } /* a real jump lands with a kick; a trick gives more */; if mine { sound?.play(.land); shake = max(shake, 0.35) }; if k.tricked { k.boost = max(k.boost, 1.25); k.tank = min(1, k.tank + 0.22); k.cheer = 1; if mine { applause = 1; tally.tricks += 1; popup("Trick landed", "sparkles"); sound?.play(.boost); sound?.voice(k.racer, happy: true) } } }
                k.air = 0; k.tricked = false; k.hop = false; k.vy = 0 }
        }
        k.wet = max(0, k.wet - dt); k.dry = max(0, k.dry - dt) // puddles only splash
        for p in t.puddles where k.grounded && k.dry <= 0 && abs(k.speed) > 7 && abs(k.lateral - p.lat) < p.r + 0.7 { var d = (k.s - p.s).truncatingRemainder(dividingBy: t.length); if d > t.length/2 { d -= t.length }; if d < -t.length/2 { d += t.length }; if abs(d) < p.r*1.3 { k.wet = 0.18; k.dry = 0.6; if mine && phase == .racing { sound?.play(.splash) } } }
        for p in t.pads where k.grounded && k.boost < 0.8 && simd_distance(t.position(p.s, lateral: p.lat), k.pos) < 3.8 { k.boost = 1.15; k.tank = min(1, k.tank + 0.08); if mine { sound?.play(.boost) } }
        // Slipstream: tuck in close behind someone
        let tow = karts.contains { o in guard o !== k else { return false }; let d = o.pos - k.pos, f = simd_dot(d, k.forward); return f > 3 && f < 15 && abs(simd_dot(d, Track.right(k.forward))) < 2.1 && k.speed > 22 }
        let drafting = k.draft > 0.35; k.draft = clamp(k.draft + (tow ? dt : -dt*1.6), 0, 0.8)
        if k.draft > 0.35 { k.tank = min(1, k.tank + dt*0.2); if mine { tally.draft += dt; if !drafting { sound?.play(.draft) } } }
    }
    /// Whoever gets past someone close by gives them a little wave, and the one passed pouts for a moment.
    private func overtakes(_ dt: Float) {
        for k in karts { k.wave = max(0, k.wave - dt); k.pout = max(0, k.pout - dt) }
        if phase == .racing { for a in karts { for b in karts where a !== b && a.lastS < b.lastS && a.s > b.s && a.s - b.s < 6 && simd_distance(a.pos, b.pos) < 9 { if a.wave <= 0 { a.wave = 1.3 }; if b.pout <= 0 { b.pout = 1 } } } }
        for k in karts { k.lastS = k.s }
    }
    private func contain(_ k: Kart, _ dt: Float) {
        (k.s, k.lateral) = world.track.project(k.pos, near: k.s); let w = world.track.wall(k.s)
        if abs(k.lateral) > w { let l = clamp(k.lateral, -w, w), t = world.track.tangent(k.s); k.pos += Track.right(t)*(l - k.lateral); k.lateral = l; k.speed -= k.speed*1.3*dt
            let d = wrapAngle(atan2(t.x, t.z) - k.heading); if abs(d) < 1.5 { k.heading += d*ease(3.5, dt) }; if k === player && dt > 0 && k.speed > 9 && phase == .racing { scrape = 1; shake = max(shake, 0.1) } }
    }
    private func bump(_ dt: Float) {
        rivalPit = max(0, rivalPit - dt)
        for i in karts.indices { for j in karts.indices where j > i {
            let a = karts[i], b = karts[j]; var d = b.pos - a.pos; guard abs(d.y) < 2.5 else { continue }; d.y = 0; let len = simd_length(d); guard len < 2.9 else { continue }
            d = len > 0.01 ? d/len : V3(1,0,0); a.pos -= d*(2.9 - len)/2; b.pos += d*(2.9 - len)/2; contain(a, 0); contain(b, 0)
            // Both karts get a shove in proportion to how hard they met, which wears off in a moment. After the line, karts only nudge apart
            let closing = simd_dot(a.forward*a.speed - b.forward*b.speed, d); guard a.touched <= 0 || b.touched <= 0, phase != .countdown, !(phase == .finished && (a.finish != nil || b.finish != nil)) else { continue }; let j = clamp(1.6 + closing*0.4, 1.6, 6.5); a.touched = 0.35; b.touched = 0.35; a.knock -= d*j; b.knock += d*j; a.squashSpeed -= j*0.16; b.squashSpeed -= j*0.16
            if phase == .racing && a.grounded && b.grounded { if !pit(a, on: b) { _ = pit(b, on: a) } }
            if a === player || b === player { shake = max(shake, 0.1 + j*0.035); sound?.play(.bump); onRumble(0.25 + j*0.09, 0.45, 0.1); let o = a === player ? b : a; if j > 3.6 { sound?.voice(o.racer, happy: false, volume: 0.5, pan: clamp(o.lateral - player.lateral, -1, 1)*0.5) } }
        } }
    }
    /// A PIT, if `h` has just put its front into the back corner of `v` the way `Pit` says. Returns whether it landed.
    private func pit(_ h: Kart, on v: Kart) -> Bool {
        let rel = h.pos - v.pos, back = -simd_dot(rel, v.forward), side = simd_dot(rel, V3(cos(v.heading), 0, -sin(v.heading))) // v's left
        guard h === player || (v === player && rivalPit <= 0), back > 0, Pit.corner.contains(atan2(abs(side), back)), simd_dot(h.forward, v.forward) > Pit.aligned, h.speed - v.speed > Pit.faster,
              h.steer*(side > 0 ? -1 : 1) > Pit.into || wrapAngle(h.heading - v.heading)*(side > 0 ? -1 : 1) > Pit.angled, v.fish <= 0, v.pitCalm <= 0, v.stun <= 0, v.shield <= 0, v.finish == nil, h.finish == nil else { return false }
        if h !== player { rivalPit = Pit.rivals }
        v.fish = Pit.time; v.fishDir = side > 0 ? 1 : -1; v.pitCalm = Pit.calm; v.speed *= Pit.kept; h.speed *= Pit.cost; v.driftDir = 0; v.driftTime = 0 // the nose swings towards the side it was hit on, and any drift is lost
        pits.append((h.racer.id, v.racer.id))
        if h === player { popup("Fishtailed \(v.racer.name)", "burst.fill"); sound?.play(.trick); sound?.voice(v.racer, happy: false, volume: 0.6, pan: clamp(v.lateral - player.lateral, -1, 1)*0.5) }
        if v === player { popup("Fishtail! Steer the other way", "arrow.uturn.backward"); onRumble(0.8, 0.5, 0.3); shake = max(shake, 0.5); sound?.voice(v.racer, happy: false, volume: 0.7) }
        return true
    }
    private func collect(_ k: Kart, _ dt: Float) {
        let mine = k === player
        if mine { for c in coins where c.hidden <= 0 {
            let to = k.pos + V3(0,1.1,0) - c.pos, d = simd_length(to)
            if k.magnet > 0 && d < 12 { c.pos += to/max(d, 0.1)*min(d, 62*dt) }
            if d < 2.3 && phase == .racing { c.hidden = spec.kind == .rush ? 12 : 22; tally.coins += 1; streak += 1; streakTime = 1.6; k.tank = min(1, k.tank + 0.04); sound?.coin(streak); emit(.coin(tally.coins)) }
        } }
        for g in gifts where g.hidden <= 0 && simd_distance(g.home, k.pos + V3(0,1.2,0)) < 2.6 {
            g.hidden = 5; let lead = standings.first === k
            let pool: [Gift] = !mine ? (coach == nil ? [.turbo, .shield, .yarn] : [.turbo, .shield]) : spec.kind == .rush ? [.magnet, .magnet, .turbo] : lead ? [.shield, .shield, .magnet, .turbo] : [.turbo, .turbo, .yarn, .yarn, .magnet, .shield]
            if mine { tally.gifts += 1; sound?.play(.gift) }; open(pool.randomElement()!, k)
        }
    }
    /// Gifts go off the moment you drive through them, so there's never a button to remember.
    func open(_ g: Gift, _ k: Kart) {
        let mine = k === player
        switch g {
        case .turbo: k.tank = 1; if !mine { k.boost = 1.2 }
        case .shield: k.shield = 8
        case .magnet: k.magnet = 8
        case .yarn: let y = YarnBall(k); yarn.append(y); actors.addChildNode(y.node); if mine { popup("Yarn thrown", "circle.dotted.circle") }
        }
    }
    private func rollYarn(_ dt: Float) {
        for y in yarn {
            y.life -= dt; y.s += 64*dt
            if let t = karts.filter({ $0 !== y.owner && $0.s > y.s - 3 && $0.s - y.s < 70 }).min(by: { $0.s < $1.s }) { y.lat += clamp(t.lateral - y.lat, -15*dt, 15*dt) }
            let p = world.track.position(y.s, lateral: y.lat, up: 0.95); y.node.simdPosition = p; y.node.simdEulerAngles = V3(y.s, world.track.heading(y.s), 0)
            for k in karts where k !== y.owner && simd_distance(k.pos + V3(0,0.9,0), p) < 2.6 {
                let mine = k === player; if k.shield > 0 { k.shield = 0; if mine { popup("Blocked", "shield.fill"); sound?.play(.gift) } } else { k.stun = 1.15; k.boost = 0; if mine { emit(.hit); sound?.play(.hit); onRumble(1, 0.6, 0.4); sound?.voice(k.racer, happy: false); shake = 1 } else if y.owner === player { popup("Hit \(k.racer.name)", "scope"); sound?.play(.gift); sound?.voice(k.racer, happy: false, volume: 0.6) } }
                y.life = 0; break
            }
            if y.life <= 0 { y.node.removeFromParentNode() }
        }
        yarn.removeAll { $0.life <= 0 }
    }

    // MARK: Presentation

    private func pose(_ k: Kart, _ dt: Float) {
        let t = world.track, m = k.model, f = k.forward, rel = wrapAngle(k.heading - t.heading(k.s))
        // Lean the kart with the slope of the road beneath it
        let ds = cos(rel)*1.6, dl = -sin(rel)*1.6, fs = sin(rel)*1.2, fl = cos(rel)*1.2
        let wantPitch = k.grounded ? -atan2(t.support(k.s+ds, k.lateral+dl) - t.support(k.s-ds, k.lateral-dl), 3.2) : clamp(-k.vy*0.03, -0.35, 0.3), wantRoll = k.grounded ? clamp(-atan2(t.support(k.s+fs, k.lateral+fl) - t.support(k.s-fs, k.lateral-fl), 2.4), -0.3, 0.3) : 0
        k.pitch += (wantPitch - k.pitch)*ease(14, dt); k.roll += (wantRoll - k.roll)*ease(7, dt)
        let spin = k.stun > 0 ? (1.15 - k.stun)/1.15*4 * .pi : 0, flip = k.trick > 0 ? (0.5 - k.trick)/0.5*2 * .pi : 0, tail = k.fish > 0 ? k.fishDir*0.55*sin((1 - k.fish/Pit.time) * .pi) : 0
        m.root.simdPosition = k.pos + V3(0, k.stun > 0 ? sin(k.stun/1.15 * .pi)*0.9 : 0, 0); _ = f
        m.root.simdOrientation = simd_quatf(angle: k.heading, axis: V3(0,1,0))*simd_quatf(angle: k.pitch, axis: V3(1,0,0))*simd_quatf(angle: -k.roll, axis: V3(0,0,1))*simd_quatf(angle: k.slide + spin + flip + tail, axis: V3(0,1,0))
        m.body.simdEulerAngles.z = k.steer*0.07*min(1, abs(k.speed)/20) + k.driftDir*0.07 + m.sway
        // Springs: everything squashes a little when it lands or gets shoved
        k.squashSpeed += (-k.squash*320 - k.squashSpeed*17)*min(dt, 0.02); k.squash = clamp(k.squash + k.squashSpeed*min(dt, 0.02), -0.2, 0.14); m.body.simdScale = V3(1 - k.squash*0.45, 1 + k.squash, 1 - k.squash*0.45)
        // A rival right in front of the camera disappears until it moves on, so it never hides the road
        if k !== player { let near = simd_distance(k.pos + V3(0,1.7,0), rig.camera.simdPosition), was = k.fade; if near < 7.2 || near > 7.9 || (was > 0 && was < 1) { k.fade = clamp(was + (near < (k.leaving ? 7.9 : 7.2) ? -5 : 5)*dt, 0, 1); k.leaving = k.fade < was }; if k.fade != was { m.dissolve(k.fade) } }
        // Faces: look at whoever is close, celebrate a trick or a podium, sulk after a bad race
        let beside = phase == .menu ? nil : karts.filter { $0 !== k && simd_distance($0.pos, k.pos) < 10 }.min { simd_distance_squared($0.pos, k.pos) < simd_distance_squared($1.pos, k.pos) }, look: Float = beside.map { (o: Kart) -> Float in let d = o.pos - k.pos; return clamp(wrapAngle(atan2(d.x, d.z) - k.heading), -1.05, 1.05) } ?? 0
        k.gaze += ((k.driftDir == 0 ? look : 0) - k.gaze)*ease(3.5, dt)
        if phase == .finished, k.finish != nil || k === player { let glad = pleased(k); k.cheer = clamp(k.cheer + (glad ? 1.4 : -2)*dt, 0, 1); k.sulk = clamp(k.sulk + (glad ? -2 : 1.2)*dt, 0, 1) } else if phase != .menu { k.cheer = max(0, k.cheer - dt*1.1) }
        let demo = phase == .menu && shot == .trail && k === player; m.stream(demo) // the garage shows a trail as if the kart were boosting
        m.animate(speed: demo ? 34 : k.speed, steer: k.steer, time: clock + Float(k.racer.id)*1.7, dt: dt, boosting: k.boost > 0 || demo, cheer: k.cheer, sulk: k.sulk, gaze: k.gaze, shock: k.stun > 0 || (!k.grounded && k.air > 0.3), wave: k.wave, pout: k.pout)
        m.bubble.isHidden = k.shield <= 0 || (k.shield < 1.5 && sin(k.shield*25) > 0); m.halo.opacity += ((k.magnet > 0 && phase == .racing ? CGFloat(k.fade) : 0) - m.halo.opacity)*CGFloat(ease(6, dt)); m.halo.isHidden = m.halo.opacity < 0.01
        k.flare = max(0, k.flare - dt); m.trail.birthRate = k.boost > 0 || demo ? 75 : 0; m.sparks.birthRate = k.flare > 0 ? 700 : k.driftDir != 0 && k.grounded ? [0, 150, 230, 320][k.driftLevel] : 0 // the sparks thicken as the charge builds, and spray as a burst goes
        if k.driftLevel > 0 { m.sparks.particleColor = rgb([0xFFFFFF, 0xFFE9C0, 0x3FE0FF, 0xFF5FB8][k.driftLevel]) } /* a burst's spray keeps its colour */; m.dust.birthRate = k.grounded && abs(k.lateral) > t.half + 0.9 && abs(k.speed) > 6 ? 45 : 0; m.dust.particleColor = rgb(world.theme.low)
        // What the ground does: petals and snow swirl up, puddles splash, tires leave marks
        let fast = k.grounded && abs(k.lateral) < t.half + 0.5 && k.speed > 13 && phase != .menu, slip = k.driftDir != 0, id = world.theme.id
        m.wake.birthRate = !fast || id == 1 ? 0 : CGFloat(clamp(k.speed/38, 0, 1.3))*[16, 0, 18, 46, 26][id]*(slip ? 2.2 : 1); m.splash.birthRate = k.wet > 0 ? 520 : 0
        for (w, x) in [Float(-1.22), 1.22].enumerated() { let n = k.racer.id*2 + w, r = Track.right(V3(sin(k.heading + k.slide), 0, cos(k.heading + k.slide))), b = V3(sin(k.heading + k.slide), 0, cos(k.heading + k.slide))
            if fast && k.stun <= 0 && (marks.always || slip) && abs(k.lateral + x) < t.half { var p = k.pos + r*x - b*1.28; let tg = t.tangent(k.s), d = p - k.pos; p.y = t.ground(k.s + simd_dot(d, tg), k.lateral + simd_dot(d, Track.right(tg))) + 0.065; marks.roll(n, to: p, across: r*(slip ? 0.3 : 0.23), time: clock) } else { marks.lift(n) } }
    }
    private func pleased(_ k: Kart) -> Bool {
        switch spec.kind { case .race: standings.firstIndex { $0 === k }! < 3; case .rush: tally.coins >= EventSpec.rushGoals[spec.world][0]; case .trial: (k.finish ?? raceTime) <= EventSpec.trialTimes[spec.world][0]; case .free: true }
    }
    private func aim(_ p: V3, _ look: V3, up: V3 = V3(0,1,0)) { rig.camera.simdPosition = p; rig.camera.simdLook(at: look, up: up, localFront: V3(0,0,-1)) }
    private func menuCamera(_ dt: Float) {
        let t = world.track, k = player, c = rig.lens; var p: V3, look: V3, fov: CGFloat
        // Home to the worlds screen is a big sweep up over the hills to a stretch of track further on; with Reduce Motion, a short glide
        if shot == .flyby && lastShot != .flyby && camReady { sweeping = !calm && lastShot == .hero; flyS = world.nearest(camPos) + (sweeping ? 150 : -12) }
        lastShot = shot
        switch shot {
        case .flyby:
            flyS += dt*(calm ? 2.5 : 17); let s = flyS; p = t.position(s, lateral: sin(flyS*0.011)*7, up: 8.5 + sin(flyS*0.017)*3.5); look = t.position(s + 38, up: 4); fov = 66
        case .hero: // kart on the right, menu on the left
            let a = k.heading + 0.62 + (calm ? 0 : sin(clock*0.22)*0.16), d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*9.6 + V3(0,2.5 + (calm ? 0 : sin(clock*0.3)*0.25),0); look = k.pos + V3(0,1.95,0) - side*2.7*offCentre; fov = 44
        case .reveal: // closer, face on, with room on the left for the name
            let a = k.heading + 0.5 + (calm ? 0 : sin(clock*0.5)*0.1), d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*9.2 + V3(0,2.1,0); look = k.pos + V3(0,1.7,0) - side*1.5; fov = 42
        case .trail: // from behind and to one side, so the trail streams past on the left
            let a = k.heading - 2.2 + (calm ? 0 : sin(clock*0.25)*0.12), d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*12.5 + V3(0,4.2,0); look = k.pos - k.forward*1.6 + V3(0,1.3,0) + side*2.6; fov = 48
        case .garage: // turntable on the left, panel on the right
            let a = k.heading + 0.5 + clock*(calm ? 0.06 : 0.3), d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*9.4 + V3(0,3,0); look = k.pos + V3(0,1.55,0) + side*2.5*offCentre; fov = 46
        }
        let g = t.hasGroundHeight(p) + 1.4; p.y = max(p.y, g)
        // Getting there: the sweep, or a short arc over the hills; any other long way is a cut (back from a race it happens behind the curtain). Never through a hill
        let away = simd_length(SIMD2(p.x - camPos.x, p.z - camPos.z)); if sweeping && (away < 4 || shot != .flyby) { sweeping = false }; if away > 90 && !sweeping { camReady = false }
        let e = camReady ? ease(sweeping ? 1.6 : shot == .flyby ? 4 : 3.2, dt) : 1; camPos += (p + V3(0, camReady ? min(away*(sweeping ? 0.28 : 0.2), sweeping ? 34 : 14) : 0, 0) - camPos)*e; camLook += (look - camLook)*e; camReady = true
        var floor = t.hasGroundHeight(camPos); if sweeping { for o in [V3(4,0,0), V3(-4,0,0), V3(0,0,4), V3(0,0,-4)] { floor = max(floor, t.hasGroundHeight(camPos + o)) } } // keep clear of the hillside too
        camPos.y = max(camPos.y, floor + 1.4); aim(camPos, camLook)
        c.fieldOfView += (fov - c.fieldOfView)*CGFloat(e); c.colorFringeStrength = 0
        // Menus stay sharp: the kart you're dressing is the point, and only the garage panel's glass blurs what's behind it. (A camera blur here softened the kart's own nose and tail, and cost a full-screen pass.)
        c.wantsDepthOfField = false
    }
    private func chaseCamera(_ dt: Float) {
        let k = player, c = rig.lens, done = phase == .finished; if done { sinceFinish += dt }; c.wantsDepthOfField = false; lastShot = .flyby; sweeping = false // races stay sharp; back in the menus, no sweep
        camHeading += wrapAngle(k.heading + k.slide*0.35 - camHeading)*ease(done ? 2 : 5.5, dt)
        let a = camHeading + (done ? .pi*0.82 + sinceFinish*0.12 : 0), f = V3(sin(a),0,cos(a)), boosting = k.boost > 0
        var want = k.pos - f*(done ? 11 : boosting ? 9.8 : 8.8) + V3(0, done ? 3.2 : 4.5, 0); want.y = max(want.y, world.track.hasGroundHeight(want) + 1.3)
        let e = phase == .countdown ? ease(1.7, dt) : done ? ease(2.2, dt) : 1
        if phase == .racing { let h = ease(16, dt), v = ease(9, dt); camPos.x += (want.x - camPos.x)*h + k.forward.x*k.speed*dt*(1-h); camPos.z += (want.z - camPos.z)*h + k.forward.z*k.speed*dt*(1-h); camPos.y += (want.y - camPos.y)*v } else { if done { let v = k.forward*k.speed*dt; camPos += v; camLook += v }; camPos += (want - camPos)*e }
        let side = V3(f.z,0,-f.x), turning = done || phase == .countdown ? 0 : min(1, abs(k.speed)/30) // `side` points left
        lookIn += ((k.steer*0.5 + k.driftDir*0.9)*turning - lookIn)*ease(3.5, dt); lean += ((calm ? 0 : k.steer*0.014 + k.driftDir*0.032)*turning - lean)*ease(5, dt) // look into the bend and lean with it
        dipSpeed += (-dip*150 - dipSpeed*17)*min(dt, 0.02); dip = clamp(dip + dipSpeed*min(dt, 0.02), -0.5, 0.3); let sink = V3(0, calm ? 0 : dip, 0)
        let look = k.pos + f*(done ? 0 : 7) + V3(0, done ? 1.9 : 1.7, 0) + (done ? -side*3.1 : side*lookIn); camLook += (look - camLook)*(phase == .racing ? ease(22, dt) : ease(3, dt))
        shake = max(0, shake - dt*2.2); let q = calm ? 0 : shake*0.22 + (boosting ? 0.018 : 0); aim(camPos + sink + V3(sin(clock*61), sin(clock*53 + 1), 0)*q, camLook + sink*0.6 + V3(sin(clock*47 + 2), sin(clock*59), 0)*q, up: simd_normalize(V3(0,1,0) + side*lean))
        punch = max(0, punch - dt*2.5); c.fieldOfView += (CGFloat(done ? 46 : (boosting ? (calm ? 70 : 79) : 60 + min(8, abs(k.speed)*0.18)) + (calm ? 0 : punch*7)) - c.fieldOfView)*CGFloat(ease(done ? 2 : 5, dt)); /* a burst launches: the view widens a touch past a boost's for a moment */ c.colorFringeStrength += ((boosting && !done && !calm ? 0.3 : 0) - c.colorFringeStrength)*CGFloat(ease(6, dt)); streaks.birthRate = calm || done ? 0 : boosting ? 110 : k.draft > 0.35 ? 55 : 0
        // Looking behind: straight round to the front of the kart and back, with no swing. The usual camera carries on underneath, so letting go is back where it was.
        // Steering stays the kart's own, as in other kart games. The speed streaks fly the wrong way from here, so they rest.
        if behind && !done { let ahead = V3(sin(k.heading), 0, cos(k.heading)); var p = k.pos + ahead*8.8 + V3(0, 4.5, 0); p.y = max(p.y, world.track.hasGroundHeight(p) + 1.3); aim(p, k.pos - ahead*7 + V3(0, 1.7, 0)); streaks.birthRate = 0 }
    }
}
extension Track { func hasGroundHeight(_ p: V3) -> Float { theme.hasGround ? max(terrain(p.x, p.z).height, theme.water ?? -999) : -999 } }
private extension simd_float4x4 {
    init(translation p: V3, yaw a: Float, scale k: Float) { let c = cos(a)*k, s = sin(a)*k; self.init(columns: (V4(c,0,-s,0), V4(0,k,0,0), V4(s,0,c,0), V4(p, 1))) }
}
