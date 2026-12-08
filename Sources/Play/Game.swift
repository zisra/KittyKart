import SceneKit

enum Key: Hashable { case up, down, left, right, drift, boost, confirm, back, restart }
enum Phase { case menu, countdown, racing, finished }
enum MenuShot: Equatable { case hero, garage, flyby }
enum Gift: Int, CaseIterable { case turbo, shield, magnet, yarn }

struct Controls { var gas: Float = 0, steer: Float = 0, drift = false, boost = false }   // steer: + is left

/// Everything the interface needs, sent to it about thirty times a second.
struct HUDState {
    struct Dot: Identifiable { let id: Int, x: Float, z: Float, isPlayer: Bool }
    var place = 0, field = 1, lap = 1, laps = 3, time: Float = 0, speed: Float = 0, tank: Float = 0, boosting = false, coins = 0, timeLeft: Float?
    var shield: Float = 0, magnet: Float = 0, driftLevel = 0, drafting = false, wrongWay = false, dots: [Dot] = [], order: [Int] = []
}
enum GameEvent { case count(Int), go, popup(String, String), lap(Int, final: Bool), coin(Int), hit, finished(Outcome, ghost: [Float]), paused }

final class Kart {
    let racer: Racer, model: KartModel
    var pos = V3.zero, heading: Float = 0, speed: Float = 0, steer: Float = 0, vy: Float = 0, grounded = true, air: Float = 0, trick: Float = 0, tricked = false
    var s: Float = 0, lateral: Float = 0, pitch: Float = 0, roll: Float = 0
    var boost: Float = 0, stun: Float = 0, shield: Float = 0, magnet: Float = 0, tank: Float = 0.3, burning = false
    var driftDir: Float = 0, driftTime: Float = 0, slide: Float = 0, draft: Float = 0
    var finish: Float?, lane: Float = 0, laneTimer: Float = 0, skill: Float = 1, nextBoost: Float = 6, cheer: Float = 0
    var engine: Float = 0, grip: Float = 0, tankSize: Float = 0
    var forward: V3 { V3(sin(heading), 0, cos(heading)) }
    var driftLevel: Int { driftDir == 0 ? 0 : driftTime > 1.7 ? 3 : driftTime > 0.8 ? 2 : 1 }
    init(_ r: Racer, paint: Paint? = nil, trail: Trail = Trail.all[0]) { racer = r; model = KartModel(r, paint: paint, trail: trail) }
}
final class Pickup { let node: SCNNode, home: V3; var pos: V3, hidden: Float = 0; init(_ n: SCNNode, _ p: V3) { node = n; home = p; pos = p } }
final class YarnBall { let node = SCNNode(), owner: Kart; var s: Float, lat: Float, life: Float = 5
    init(_ k: Kart) { owner = k; s = k.s + 4; lat = k.lateral; YarnBall.build(node) }
    static func build(_ n: SCNNode) { put(n, orb(0.9), material(0xFF6F9C, .fur), .zero); for i in 0..<7 { put(n, hoop(0.87, 0.075), material(i % 2 == 0 ? 0xFFA6C4 : 0xF0507F, .fur), .zero, rot: V3(Float(i)*0.6, 0, Float(i)*1.1)) } } }

final class Game: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene(), rig = Rig()
    private(set) var world: World, karts: [Kart] = [], player: Kart, spec = EventSpec(world: 0, kind: .race), phase = Phase.menu, paused = false
    private(set) var raceTime: Float = 0, tally = Tally(), frames = 0
    var shot = MenuShot.hero, autopilot = false, casual = false
    var onHUD: (HUDState) -> Void = { _ in }, onEvent: (GameEvent) -> Void = { _ in }
    let sound: Sound?

    private let actors = SCNNode(), headlight = SCNNode(), streaks = SCNParticleSystem(), weather = SCNParticleSystem(), weatherNode = SCNNode(), confetti = SCNParticleSystem()
    private var coins: [Pickup] = [], gifts: [Pickup] = [], yarn: [YarnBall] = []
    private var ghost: KartModel?, ghostPath: [Float] = [], recording: [Float] = [], recordClock: Float = 0
    private var clock: Float = 0, count: Float = 0, last: TimeInterval = 0, hudClock: Float = 0, lap = 1, gasHeld: Float = 0, streak = 0, streakTime: Float = 0, shake: Float = 0, sinceFinish: Float = 0
    private var camHeading: Float = 0, camPos = V3(0, 10, 0), camLook = V3.zero, flyS: Float = 0, camReady = false

    // Keys and commands arrive on the main thread, and the game runs on the render thread.
    private let lock = NSLock(); private var held = Set<Key>(), queue: [(Game) -> Void] = []
    func press(_ k: Key) { lock.lock(); held.insert(k); lock.unlock() }
    func release(_ k: Key) { lock.lock(); held.remove(k); lock.unlock() }
    func releaseAll() { lock.lock(); held = []; lock.unlock() }
    func run(_ f: @escaping (Game) -> Void) { lock.lock(); queue.append(f); lock.unlock() }

    init(world w: World, racer: Racer, paint: Paint, trail: Trail, sound: Sound?) {
        world = w; self.sound = sound; player = Kart(racer, paint: paint, trail: trail)
        super.init()
        scene.rootNode.addChildNode(actors); scene.rootNode.addChildNode(rig.camera); scene.rootNode.addChildNode(rig.sun)
        let h = SCNLight(); h.type = .spot; h.color = rgb(0xFFEFD0); h.intensity = 0; h.spotInnerAngle = 20; h.spotOuterAngle = 70; h.attenuationStartDistance = 4; h.attenuationEndDistance = 55
        headlight.light = h; headlight.simdPosition = V3(0, 1.4, 2.4); headlight.simdEulerAngles = V3(-0.09, .pi, 0)
        streaks.particleImage = KartModel.dot; streaks.birthRate = 0; streaks.particleLifeSpan = 0.32; streaks.particleSize = 0.02; streaks.stretchFactor = 0.05; streaks.particleVelocity = 75; streaks.emittingDirection = SCNVector3(0,0,1); streaks.spreadingAngle = 2
        streaks.emitterShape = SCNTube(innerRadius: 3.6, outerRadius: 6.5, height: 0.2); streaks.birthLocation = .volume; streaks.blendMode = .additive; streaks.isLightingEnabled = false; streaks.isLocal = true; streaks.particleIntensity = 0.7
        let sn = SCNNode(); sn.simdPosition = V3(0,0,-16); sn.simdEulerAngles.x = 0; sn.addParticleSystem(streaks); rig.camera.addChildNode(sn)
        weatherNode.addParticleSystem(weather); scene.rootNode.addChildNode(weatherNode)
        enter(w); setPlayer(racer, paint, trail, [0,0,0])
    }

    // MARK: Setting the stage

    private func enter(_ w: World) {
        world.root.removeFromParentNode(); world = w; scene.rootNode.addChildNode(w.root)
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
        case 0: set(70, 6, 0.11, 0xFFD3E2, SCNVector3(0.4,-0.35,0.2), glow: false); weather.particleImage = petal
        case 1: set(40, 6, 0.05, 0xFFE0A8, SCNVector3(0.3,0.1,0), glow: true)
        case 2: set(60, 6, 0.1, 0xD8FF8A, SCNVector3(0,0.08,0), glow: true)
        case 3: set(420, 6, 0.09, 0xFFFFFF, SCNVector3(0.3,-0.9,0.2), glow: false)
        default: set(120, 6, 0.08, 0xFFC0F0, SCNVector3(0,0.15,0), glow: true)
        }
    }
    func show(_ w: World) { if w !== world { enter(w); park() } }
    private var paintID = 0
    func setPlayer(_ r: Racer, _ p: Paint, _ t: Trail, _ up: [Int]) {
        paintID = p.id
        if r.id != player.racer.id || karts.isEmpty { player.model.root.removeFromParentNode(); player = Kart(r, paint: p, trail: t); karts = [player] }
        player.model.setPaint(p); player.model.setTrail(t); player.engine = Float(up[0]); player.grip = Float(up[1]); player.tankSize = Float(up[2])
        if phase == .menu { park(); player.cheer = 1 }
    }
    /// Puts the kart on show by the start line, for the menus.
    func park() {
        phase = .menu; paused = false; clearRace(); karts = [player]; actors.addChildNode(player.model.root); player.model.root.addChildNode(headlight); reset(player, s: 15, lat: -2); sound?.engine(-1, drifting: false)
    }
    private func clearRace() {
        actors.childNodes.forEach { $0.removeFromParentNode() }; coins = []; gifts = []; yarn = []; ghost = nil; recording = []; ghostPath = []; streaks.birthRate = 0
    }
    private func reset(_ k: Kart, s: Float, lat: Float) {
        k.s = s; k.lateral = lat; k.pos = world.track.position(s, lateral: lat); k.heading = world.track.heading(s); k.speed = 0; k.steer = 0; k.vy = 0; k.grounded = true; k.air = 0; k.trick = 0; k.tricked = false
        k.boost = 0; k.stun = 0; k.shield = 0; k.magnet = 0; k.tank = 0.3; k.driftDir = 0; k.driftTime = 0; k.slide = 0; k.draft = 0; k.finish = nil; k.lane = lat; k.laneTimer = 0; k.cheer = 0; k.burning = false; k.nextBoost = .random(in: 5...12)
        k.model.sparks.birthRate = 0; k.model.trail.birthRate = 0; k.model.dust.birthRate = 0; pose(k, 1)
    }
    func start(_ e: EventSpec, on w: World, ghost g: [Float]) {
        if w !== world { enter(w) }
        spec = e; clearRace(); tally = Tally(); karts = [player]
        if e.kind == .race {
            var paints = Paint.all.map(\.id).filter { $0 != paintID }.shuffled()
            let rivals = Racer.all.filter { $0.id != player.racer.id }.shuffled()
            for (i, r) in rivals.enumerated() { let k = Kart(r, paint: Paint.all[paints.removeFirst()]); k.skill = w.theme.rivalSkill + 0.018 - Float(i)*0.017; karts.insert(k, at: i) }
        }
        for (i, k) in karts.enumerated() { actors.addChildNode(k.model.root); reset(k, s: -5 - Float(i)*4.2, lat: karts.count == 1 ? 0 : i % 2 == 0 ? -3.6 : 3.6) }
        player.model.root.addChildNode(headlight); buildPickups()
        if e.kind == .trial && g.count >= 8 { ghostPath = g; let m = KartModel(player.racer); m.setGhost(); ghost = m; actors.addChildNode(m.root) }
        camHeading = player.heading; camPos = player.pos - player.forward*16 + V3(0,9,0); camLook = player.pos
        phase = .countdown; count = 4.2; raceTime = 0; lap = 1; paused = false; gasHeld = 0; streak = 0; shake = 0; sinceFinish = 0; recordClock = 0
        sound?.music(w.theme, racing: true)
    }
    func setPaused(_ p: Bool) { guard phase == .countdown || phase == .racing else { return }; paused = p; actors.isPaused = p }

    static func coinNode() -> SCNNode {
        let n = SCNNode(), gold = material(0xFFC93E, .chrome); gold.roughness.contents = NSNumber(value: 0.25); gold.emission.contents = rgb(0xFF9A1E); gold.emission.intensity = 0.28
        let pale = material(0xFFE9A0, .chrome); pale.emission.contents = rgb(0xFFC04A); pale.emission.intensity = 0.45
        put(n, rod(0.72, 0.13, 32), gold, .zero, rot: V3(.pi/2,0,0)); put(n, hoop(0.7, 0.09), pale, .zero, rot: V3(.pi/2,0,0))
        for z: Float in [-0.08, 0.08] { put(n, orb(0.22, 14), pale, V3(0,-0.13,z), scale: V3(1.1,0.9,0.3)); for (x, y) in [(-0.3,0.1),(-0.11,0.26),(0.11,0.26),(0.3,0.1)] as [(Float, Float)] { put(n, orb(0.09, 10), pale, V3(x,y,z), scale: V3(1,1.2,0.4)) } }
        return n
    }
    static func giftNode(_ c: Int, _ ribbon: Int) -> SCNNode {
        let n = SCNNode(), b = material(c, .paint(0.2)), r = material(ribbon, .glow(0.5)); put(n, block(1.7,1.7,1.7,0.24), b, .zero); put(n, block(1.78,1.78,0.34,0.1), r, .zero); put(n, block(0.34,1.78,1.78,0.1), r, .zero)
        for x: Float in [-1, 1] { put(n, hoop(0.28,0.1), r, V3(x*0.3,1.05,0), rot: V3(.pi/2,0,x*0.4)) }; return n
    }
    private func buildPickups() {
        let t = world.track, rush = spec.kind == .rush, groups = rush ? 15 : 9; var g = SeededRNG(UInt64(spec.world*31 + 5))
        let proto = Game.coinNode().flattenedClone()
        for k in 0..<groups {
            let s0 = t.length*(Float(k) + 0.6)/Float(groups), shape = Int(g.f(0, 3.99)), side: Float = g.f(0,1) < 0.5 ? -1 : 1, m = t.half - 2.8
            for i in 0..<5 {
                let u = Float(i)/4, lat: Float = [side*m*0.6, side*(u*2 - 1)*m*0.8, sin(u * .pi)*side*m*0.9, (i % 2 == 0 ? 1 : -1)*1.3 + side*2.5][shape], s = s0 + Float(i)*3.6; if s > t.length - 38 { continue } // keep the grid clear
                let n = proto.clone(); actors.addChildNode(n); coins.append(Pickup(n, t.position(s, lateral: lat, up: 1.15 + t.rampLift(s, lat))))
            }
        }
        if spec.kind != .trial { for (i, p) in t.gifts.enumerated() { let n = Game.giftNode([world.theme.accent, world.theme.accent2, 0x8C7BF0, 0x5FD0A8][i % 4], 0xFFF3C8); actors.addChildNode(n); gifts.append(Pickup(n, t.position(p.s, lateral: p.lat, up: 1.6))) } }
    }

    var standings: [Kart] { karts.sorted { a, b in switch (a.finish, b.finish) { case let (x?, y?): x < y; case (_?, nil): true; case (nil, _?): false; default: a.s > b.s } } }

    // MARK: Loop

    func renderer(_ r: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        frames += 1; let dt = last == 0 ? 1/60 : min(t - last, 0.1); last = t; SCNTransaction.animationDuration = 0
        let n = max(1, Int((dt*61).rounded(.up))); for _ in 0..<n { update(Float(dt)/Float(n)) }
    }
    func update(_ dt: Float) {
        lock.lock(); let keys = held, jobs = queue; queue = []; lock.unlock(); jobs.forEach { $0(self) }
        if paused { return }
        clock += dt
        if phase == .menu { menuCamera(dt); player.cheer = max(0, player.cheer - dt*0.8); pose(player, dt); finishFrame(dt); return }
        if phase == .countdown {
            let before = Int(ceil(count)); count -= dt; let now = Int(ceil(count)); gasHeld = keys.contains(.up) ? gasHeld + dt : 0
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
                    c.gas = (keys.contains(.up) ? 1 : 0) - (keys.contains(.down) ? 1 : 0); c.steer = (keys.contains(.left) ? 1 : 0) - (keys.contains(.right) ? 1 : 0); c.drift = keys.contains(.drift); c.boost = keys.contains(.boost)
                } else { c = think(k, dt) }
            }
            drive(k, c, dt); collect(k, dt)
            if spec.kind != .rush && k.finish == nil && k.s >= world.track.length*Float(spec.laps) { k.finish = raceTime; if k === player { finish() } }
        }
        if spec.kind == .rush && phase == .racing && raceTime >= EventSpec.rushSeconds { player.finish = raceTime; finish() }
        bump(); rollYarn(dt); record(dt)
        // After the flag, pickups shrink out of the way of the finish camera.
        func clear(_ p: V3) -> Float { phase == .finished ? clamp((simd_distance(p, rig.camera.simdPosition) - 11)/5, 0.01, 1) : 1 }
        for (i, p) in coins.enumerated() { p.hidden = max(0, p.hidden - dt); p.node.isHidden = p.hidden > 0; p.node.simdScale = V3(repeating: clear(p.pos)); if p.hidden > 0 { p.pos = p.home }; p.node.simdPosition = p.pos; p.node.simdEulerAngles.y = clock*2.6 + Float(i)*0.3 }
        for (i, p) in gifts.enumerated() { let was = p.hidden; p.hidden = max(0, p.hidden - dt); p.node.isHidden = p.hidden > 0; if was > 0 && p.hidden == 0 { p.node.simdScale = V3(repeating: 0.01) }; p.node.simdScale += (V3(repeating: clear(p.home)) - p.node.simdScale)*ease(8, dt); p.node.simdPosition = p.home + V3(0, sin(clock*2.2 + Float(i))*0.25, 0); p.node.simdEulerAngles = V3(sin(clock + Float(i))*0.15, clock*1.1 + Float(i), 0) }
        streakTime -= dt; if streakTime <= 0 { streak = 0 }
        karts.forEach { pose($0, dt) }; chaseCamera(dt); finishFrame(dt)
        let now = clamp(Int(floor(player.s/world.track.length)) + 1, 1, spec.laps)
        if now > lap && phase == .racing { lap = now; if spec.kind != .rush { emit(.lap(now, final: now == spec.laps)); sound?.play(.lap); if now == spec.laps { sound?.hurry() } } }
        hudClock += dt; if hudClock > 1/30 { hudClock = 0; sendHUD() }
        sound?.engine(phase == .racing ? player.speed : -1, drifting: player.driftDir != 0 && player.grounded)
    }
    private func finishFrame(_ dt: Float) {
        world.update(time: clock, camera: rig.camera.simdPosition); weatherNode.simdPosition = rig.camera.simdPosition + rig.camera.simdWorldFront*24 + V3(0,3,0)
    }
    private func emit(_ e: GameEvent) { let f = onEvent; DispatchQueue.main.async { f(e) } }
    private func popup(_ t: String, _ symbol: String) { emit(.popup(t, symbol)) }
    private func sendHUD() {
        var h = HUDState(); let order = standings
        h.place = order.firstIndex { $0 === player }!; h.field = karts.count; h.lap = lap; h.laps = spec.laps; h.time = player.finish ?? raceTime; h.speed = abs(player.speed)*3.1; h.tank = player.tank; h.boosting = player.boost > 0; h.coins = tally.coins
        if spec.kind == .rush { h.timeLeft = max(0, EventSpec.rushSeconds - raceTime) }
        h.shield = player.shield/8; h.magnet = player.magnet/8; h.driftLevel = player.driftLevel; h.drafting = player.draft > 0.35
        h.wrongWay = phase == .racing && player.speed > 3 && simd_dot(player.forward, world.track.tangent(player.s)) < -0.35
        h.dots = karts.map { .init(id: $0.racer.id, x: $0.pos.x, z: $0.pos.z, isPlayer: $0 === player) }; h.order = order.map(\.racer.id)
        let f = onHUD; DispatchQueue.main.async { f(h) }
    }
    private func finish() {
        phase = .finished; sinceFinish = 0; let order = standings, place = order.firstIndex { $0 === player }!
        if spec.kind != .race || place < 3 { party() }
        // Rivals still on track get an estimated time, so the table is complete.
        let rows = order.map { k in (racer: k.racer.id, time: k.finish ?? (spec.kind == .race ? raceTime + max(0.2, (world.track.length*Float(spec.laps) - k.s)/37) : nil)) }
        emit(.finished(Outcome(spec: spec, place: spec.kind == .race ? place : nil, time: spec.kind == .rush ? nil : player.finish, tally: tally, rows: rows), ghost: recording)); sound?.play(.win); sendHUD()
    }
    private func party() {
        confetti.particleImage = drawImage(16, 24) { $0.setFillColor(.white); $0.fill(CGRect(x: 2, y: 2, width: 12, height: 20)) }
        confetti.birthRate = 260; confetti.emissionDuration = 1.2; confetti.loops = false; confetti.particleLifeSpan = 5; confetti.particleSize = 0.16; confetti.particleVelocity = 13; confetti.particleVelocityVariation = 6; confetti.spreadingAngle = 60; confetti.emittingDirection = SCNVector3(0,1,0)
        confetti.acceleration = SCNVector3(0,-5,0); confetti.dampingFactor = 0.8; confetti.particleAngleVariation = 360; confetti.particleAngularVelocity = 320; confetti.particleAngularVelocityVariation = 200; confetti.particleColor = rgb(0xFF6F9C); confetti.particleColorVariation = SCNVector4(1, 0.15, 0, 0); confetti.isLightingEnabled = false
        let n = SCNNode(); n.addParticleSystem(confetti); n.simdPosition = V3(0,1,0); player.model.root.addChildNode(n); n.runAction(.sequence([.wait(duration: 7), .removeFromParentNode()]))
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
        let inside = clamp(-ahead*260, -1, 1)*(t.half - 3.4), line = mix(k.lane, inside, min(1, abs(ahead)*55)), look = t.position(k.s + 8 + k.speed*0.36, lateral: line) - k.pos
        let diff = wrapAngle(atan2(look.x, look.z) - k.heading)
        var c = Controls(gas: k.skill, steer: clamp(diff*2.8, -1, 1)); k.nextBoost -= dt
        if k === player && casual { c.gas = 1 } else if k === player { c.gas = 1; c.boost = phase == .racing && k.tank > 0.3 && abs(ahead) < 0.012; c.drift = phase == .racing && abs(ahead) > 0.016 && abs(diff) > 0.1 && k.speed > 20; if k.driftDir != 0 { c.drift = abs(ahead) > 0.01 && c.steer*k.driftDir > -0.5 }; if phase == .finished { c.gas = 0.5; c.boost = false; c.drift = false } }
        else {
            // Rivals ease off when far ahead and push when far behind, but only a little.
            c.gas += clamp((player.s - k.s)/90, -1, 1)*0.06
            if k.nextBoost < 0 && abs(ahead) < 0.01 { k.nextBoost = .random(in: 9...16); k.boost = 1.1 }
        }
        return c
    }
    private func drive(_ k: Kart, _ c: Controls, _ dt: Float) {
        let t = world.track, mine = k === player
        k.boost = max(0, k.boost - dt); k.stun = max(0, k.stun - dt); k.shield = max(0, k.shield - dt); k.magnet = max(0, k.magnet - dt)
        k.burning = c.boost && k.tank > 0.01 && k.stun <= 0 && k.speed > 3
        if k.burning { if k.boost <= 0 && mine { sound?.play(.boost) }; k.tank = max(0, k.tank - dt*0.46/(1 + 0.14*k.tankSize)); k.boost = max(k.boost, 0.14); if mine { tally.boost += dt } }
        let offroad = k.grounded && abs(k.lateral) > t.half + 0.9 && k.boost <= 0 && k.shield <= 0
        var top = (38 + k.engine*0.8)*k.racer.speed; if offroad { top *= 0.52 }; if k.boost > 0 { top += 14 }; if k.draft > 0.35 { top += 3.5 }
        if k.stun > 0 { k.speed -= k.speed*2.4*dt; k.driftDir = 0; k.driftTime = 0 }
        else if c.gas > 0 || k.boost > 0 { let goal = top*(k.boost > 0 ? max(c.gas, 1) : c.gas); if k.speed < goal { k.speed = min(goal, k.speed + (k.boost > 0 ? 55 : (19 + k.engine)*k.racer.accel*(1.15 - 0.6*k.speed/goal))*dt) } else { k.speed = max(goal, k.speed - (offroad ? 36 : 17)*dt) } }
        else if c.gas < 0 { k.speed = max(-10, k.speed - 46*dt) } else { k.speed -= clamp(k.speed, -13*dt, 13*dt) }

        k.steer += (c.steer - k.steer)*ease(10, dt)
        if k.grounded {
            if k.driftDir == 0 && c.drift && abs(c.steer) > 0.3 && k.speed > 15 && k.stun <= 0 { k.driftDir = c.steer > 0 ? 1 : -1; k.driftTime = 0; if mine { k.vy = 3.4; k.grounded = false; k.pos.y += 0.05 } }
            if k.driftDir != 0 {
                let was = k.driftLevel; k.driftTime += dt; k.tank = min(1, k.tank + dt*(0.17 + 0.06*Float(was))); if mine { tally.drift += dt; if k.driftLevel > was { sound?.play(.charge) } }
                if !c.drift || k.speed < 12 { if k.speed >= 12 && k.driftTime > 0.8 { k.boost = max(k.boost, k.driftTime > 1.7 ? 1.2 : 0.6); if mine { popup(k.driftTime > 1.7 ? "Perfect drift" : "Nice drift", "arrow.trianglehead.turn.up.right.circle.fill"); sound?.play(.boost) } }; k.driftDir = 0; k.driftTime = 0 }
            }
        } else if c.drift && !k.tricked && k.air > 0.16 { k.tricked = true; k.trick = 0.5; if mine { sound?.play(.trick) } }
        let hand = k.racer.handling*(1 + k.grip*0.03), turn = (k.driftDir != 0 ? k.driftDir*1.15 + k.steer*0.85 : k.steer*1.5)*hand*(k.grounded ? 1 : 0.45)
        if k.stun <= 0 { k.heading += turn*clamp(k.speed/12, -1, 1)*dt }
        k.slide += (k.driftDir*0.44 - k.slide)*ease(8, dt); k.trick = max(0, k.trick - dt); k.pos += k.forward*k.speed*dt; contain(k, dt)

        // Height: hug the road, fly off ramps and crests, land with a bump
        let g = t.ground(k.s, k.lateral), before = k.pos.y
        if k.grounded {
            if k.pos.y - g > 0.45 { k.grounded = false; k.air = 0; k.tricked = false; k.vy = clamp(k.vy, 0, 13) }
            else { k.pos.y = g; k.vy = dt > 0 ? (g - before)/dt : 0 }
        }
        if !k.grounded {
            k.air += dt; k.vy -= 27*dt; k.pos.y += k.vy*dt
            if k.pos.y <= g { k.pos.y = g; k.grounded = true
                if k.air > 0.35 { k.tank = min(1, k.tank + 0.1); if mine { sound?.play(.land); shake = max(shake, 0.35) }; if k.tricked { k.boost = max(k.boost, 0.8); k.tank = min(1, k.tank + 0.22); if mine { tally.tricks += 1; popup("Trick landed", "sparkles"); sound?.play(.boost) } } }
                k.air = 0; k.tricked = false; k.vy = 0 }
        }
        for p in t.pads where k.grounded && k.boost < 0.8 && simd_distance(t.position(p.s, lateral: p.lat), k.pos) < 3.8 { k.boost = 1.15; k.tank = min(1, k.tank + 0.08); if mine { sound?.play(.boost) } }
        // Slipstream: tuck in close behind someone
        let tow = karts.contains { o in guard o !== k else { return false }; let d = o.pos - k.pos, f = simd_dot(d, k.forward); return f > 3 && f < 15 && abs(simd_dot(d, Track.right(k.forward))) < 2.1 && k.speed > 22 }
        let drafting = k.draft > 0.35; k.draft = clamp(k.draft + (tow ? dt : -dt*1.6), 0, 0.8)
        if k.draft > 0.35 { k.tank = min(1, k.tank + dt*0.2); if mine { tally.draft += dt; if !drafting { popup("Slipstream", "wind"); sound?.play(.draft) } } }
    }
    private func contain(_ k: Kart, _ dt: Float) {
        (k.s, k.lateral) = world.track.project(k.pos, near: k.s); let w = world.track.wall(k.s)
        if abs(k.lateral) > w { let l = clamp(k.lateral, -w, w), t = world.track.tangent(k.s); k.pos += Track.right(t)*(l - k.lateral); k.lateral = l; k.speed -= k.speed*1.3*dt
            let d = wrapAngle(atan2(t.x, t.z) - k.heading); if abs(d) < 1.5 { k.heading += d*ease(3.5, dt) } }
    }
    private func bump() {
        for i in karts.indices { for j in karts.indices where j > i {
            let a = karts[i], b = karts[j]; var d = b.pos - a.pos; guard abs(d.y) < 2.5 else { continue }; d.y = 0; let len = simd_length(d); guard len < 2.9 else { continue }
            d = len > 0.01 ? d/len : V3(1,0,0); a.pos -= d*(2.9 - len)/2; b.pos += d*(2.9 - len)/2; contain(a, 0); contain(b, 0); if a === player || b === player { shake = max(shake, 0.12) }
        } }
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
            let pool: [Gift] = !mine ? [.turbo, .shield, .yarn] : spec.kind == .rush ? [.magnet, .magnet, .turbo] : lead ? [.shield, .shield, .magnet, .turbo] : [.turbo, .turbo, .yarn, .yarn, .magnet, .shield]
            if mine { tally.gifts += 1; sound?.play(.gift) }; open(pool.randomElement()!, k)
        }
    }
    /// Gifts go off the moment you drive through them, so there's never a button to remember.
    func open(_ g: Gift, _ k: Kart) {
        let mine = k === player
        switch g {
        case .turbo: k.tank = 1; if !mine { k.boost = 1.2 } else { popup("Full tank", "fuelpump.fill") }
        case .shield: k.shield = 8; if mine { popup("Bubble shield", "shield.fill") }
        case .magnet: k.magnet = 8; if mine { popup("Coin magnet", "dot.radiowaves.left.and.right") }
        case .yarn: let y = YarnBall(k); yarn.append(y); actors.addChildNode(y.node); if mine { popup("Yarn away", "circle.dotted.circle") }
        }
    }
    private func rollYarn(_ dt: Float) {
        for y in yarn {
            y.life -= dt; y.s += 64*dt
            if let t = karts.filter({ $0 !== y.owner && $0.s > y.s - 3 && $0.s - y.s < 70 }).min(by: { $0.s < $1.s }) { y.lat += clamp(t.lateral - y.lat, -15*dt, 15*dt) }
            let p = world.track.position(y.s, lateral: y.lat, up: 0.95); y.node.simdPosition = p; y.node.simdEulerAngles = V3(y.s, world.track.heading(y.s), 0)
            for k in karts where k !== y.owner && simd_distance(k.pos + V3(0,0.9,0), p) < 2.6 {
                let mine = k === player; if k.shield > 0 { k.shield = 0; if mine { popup("Blocked", "shield.fill"); sound?.play(.gift) } } else { k.stun = 1.15; k.boost = 0; if mine { emit(.hit); sound?.play(.hit); shake = 1 } else if y.owner === player { popup("\(k.racer.name) got tangled", "scope"); sound?.play(.gift) } }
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
        let wantPitch = k.grounded ? -atan2(t.ground(k.s+ds, k.lateral+dl) - t.ground(k.s-ds, k.lateral-dl), 3.2) : clamp(-k.vy*0.03, -0.35, 0.3), wantRoll = k.grounded ? -atan2(t.ground(k.s+fs, k.lateral+fl) - t.ground(k.s-fs, k.lateral-fl), 2.4) : 0
        k.pitch += (wantPitch - k.pitch)*ease(14, dt); k.roll += (wantRoll - k.roll)*ease(12, dt)
        let spin = k.stun > 0 ? (1.15 - k.stun)/1.15*4 * .pi : 0, flip = k.trick > 0 ? (0.5 - k.trick)/0.5*2 * .pi : 0
        m.root.simdPosition = k.pos + V3(0, k.stun > 0 ? sin(k.stun/1.15 * .pi)*0.9 : 0, 0); _ = f
        m.root.simdOrientation = simd_quatf(angle: k.heading, axis: V3(0,1,0))*simd_quatf(angle: k.pitch, axis: V3(1,0,0))*simd_quatf(angle: -k.roll, axis: V3(0,0,1))*simd_quatf(angle: k.slide + spin + flip, axis: V3(0,1,0))
        m.body.simdEulerAngles.z = k.steer*0.07*min(1, abs(k.speed)/20) + k.driftDir*0.07
        m.animate(speed: k.speed, steer: k.steer, time: clock + Float(k.racer.id)*1.7, dt: dt, boosting: k.boost > 0, cheer: k.cheer)
        m.bubble.isHidden = k.shield <= 0 || (k.shield < 1.5 && sin(k.shield*25) > 0); m.halo.isHidden = k.magnet <= 0
        m.trail.birthRate = k.boost > 0 ? 75 : 0; m.sparks.birthRate = k.driftDir != 0 && k.grounded ? 190 : 0
        m.sparks.particleColor = rgb([0xFFFFFF, 0xFFE9C0, 0x3FE0FF, 0xFF5FB8][k.driftLevel]); m.dust.birthRate = k.grounded && abs(k.lateral) > t.half + 0.9 && abs(k.speed) > 6 ? 45 : 0; m.dust.particleColor = rgb(world.theme.low)
    }
    private func aim(_ p: V3, _ look: V3) { rig.camera.simdPosition = p; rig.camera.simdLook(at: look, up: V3(0,1,0), localFront: V3(0,0,-1)) }
    private func menuCamera(_ dt: Float) {
        let t = world.track, k = player, c = rig.lens; var p: V3, look: V3, fov: CGFloat
        switch shot {
        case .flyby:
            flyS += dt*17; let s = flyS; p = t.position(s, lateral: sin(flyS*0.011)*7, up: 8.5 + sin(flyS*0.017)*3.5); look = t.position(s + 38, up: 4); fov = 66
        case .hero: // kart on the right, menu on the left
            let a = k.heading + 0.62 + sin(clock*0.22)*0.16, d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*9.6 + V3(0,2.5 + sin(clock*0.3)*0.25,0); look = k.pos + V3(0,1.95,0) - side*2.7; fov = 44
        case .garage: // turntable on the left, panel on the right
            let a = k.heading + 0.5 + clock*0.3, d = V3(sin(a),0,cos(a)), side = V3(d.z,0,-d.x); p = k.pos + d*9.4 + V3(0,3,0); look = k.pos + V3(0,1.55,0) + side*2.5; fov = 46
        }
        let g = t.hasGroundHeight(p) + 1.4; p.y = max(p.y, g)
        let e = camReady ? ease(shot == .flyby ? 4 : 3.2, dt) : 1; camPos += (p - camPos)*e; camLook += (look - camLook)*e; camReady = true; aim(camPos, camLook)
        c.fieldOfView += (fov - c.fieldOfView)*CGFloat(e); c.colorFringeStrength = 0
    }
    private func chaseCamera(_ dt: Float) {
        let k = player, c = rig.lens, done = phase == .finished; if done { sinceFinish += dt; k.cheer = min(1, k.cheer + dt*1.4) }
        camHeading += wrapAngle(k.heading + k.slide*0.35 - camHeading)*ease(done ? 2 : 5.5, dt)
        let a = camHeading + (done ? .pi*0.82 + sinceFinish*0.12 : 0), f = V3(sin(a),0,cos(a)), boosting = k.boost > 0
        var want = k.pos - f*(done ? 11 : boosting ? 9.8 : 8.8) + V3(0, done ? 3.2 : 4.5, 0); want.y = max(want.y, world.track.hasGroundHeight(want) + 1.3)
        let e = phase == .countdown ? ease(1.7, dt) : done ? ease(2.2, dt) : 1
        if phase == .racing { let h = ease(16, dt), v = ease(9, dt); camPos.x += (want.x - camPos.x)*h + k.forward.x*k.speed*dt*(1-h); camPos.z += (want.z - camPos.z)*h + k.forward.z*k.speed*dt*(1-h); camPos.y += (want.y - camPos.y)*v } else { if done { let v = k.forward*k.speed*dt; camPos += v; camLook += v }; camPos += (want - camPos)*e }
        let side = V3(f.z,0,-f.x), look = k.pos + f*(done ? 0 : 7) + V3(0, done ? 1.9 : 1.7, 0) - (done ? side*3.1 : .zero); camLook += (look - camLook)*(phase == .racing ? ease(22, dt) : ease(3, dt))
        shake = max(0, shake - dt*2.2); let q = shake*0.22 + (boosting ? 0.018 : 0); aim(camPos + V3(sin(clock*61), sin(clock*53 + 1), 0)*q, camLook + V3(sin(clock*47 + 2), sin(clock*59), 0)*q)
        c.fieldOfView += (CGFloat(done ? 46 : boosting ? 79 : 60 + min(8, abs(k.speed)*0.18)) - c.fieldOfView)*CGFloat(ease(done ? 2 : 5, dt)); c.colorFringeStrength += ((boosting && !done ? 0.3 : 0) - c.colorFringeStrength)*CGFloat(ease(6, dt)); streaks.birthRate = boosting && !done ? 110 : k.draft > 0.35 && !done ? 55 : 0
    }
}
extension Track { func hasGroundHeight(_ p: V3) -> Float { theme.hasGround ? max(terrain(p.x, p.z).height, theme.water ?? -999) : -999 } }
