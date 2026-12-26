import SwiftUI
import SceneKit

enum Screen { case home, worlds, garage, race, results, free }
enum GarageTab: Int, CaseIterable { case racers, karts, paint, trails
    var title: String { ["Racers", "Karts", "Paint", "Trails"][rawValue] }
    var columns: Int { [3, 4, 4, 3][rawValue] }   // of its grid, on screen and under the arrows
    var symbol: String { ["person.2.fill", "car.side.fill", "paintbrush.fill", "sparkles"][rawValue] } }
struct Popup: Identifiable, Equatable {
    let id: UUID
    let text: String
    let symbol: String
    var stamp = 0, bumps = 0   // stamp: which timer may take it away; bumps: a little bounce each time it comes again
    init(text: String, symbol: String) { id = UUID(); self.text = text; self.symbol = symbol }
}

/// Race readouts. Each value is only touched when it changes, so SwiftUI redraws as little as possible.
@Observable final class HUDModel {
    var place = 0
    var field = 1
    var lap = 1
    var laps = 3
    var time: Float = 0
    var speed = 0
    var tank: Float = 0
    var boosting = false
    var coins = 0
    var timeLeft: Float?
    var shield: Float = 0
    var magnet: Float = 0
    var charge: Float = 0   // the drift building towards its biggest burst, 0 to 1
    var chargeFrom: Float = 0   // the dial glides from where it was to the latest charge over one update, so it never guesses, stalls or jumps
    var chargeAt = Date()
    /// What the drift dial shows at a moment: one update behind the game, moving evenly between the last two charges it was sent.
    func chargeShown(at t: Date) -> Float { mix(chargeFrom, charge, Float(clamp(t.timeIntervalSince(chargeAt)*30, 0, 1))) }
    var drafting = false
    var tankPaused = false   // boost held in a drift: the drift isn't filling the tank
    var driftLevel = 0   // 0 not drifting, 1 charging, 2 blue, 3 pink: the screen's edges glow once it's charged
    /// The coin icon swells while coins come in. A spring takes it there and back, keeping its momentum when the next coin
    /// interrupts it, so one coin is a soft pop and a quick run is one smooth swell, however fast they come.
    var coinPop = false
    @ObservationIgnored private var popUntil = Date.distantPast
    var wrongWay = false
    var live = false
    var dots: [HUDState.Dot] = []
    var order: [Int] = []
    /// Whether to show the speed dial. Like the pause button, it fades after 2 seconds at rest. It stays away before the start.
    var moving = false
    @ObservationIgnored private var lastMoved = Date.distantPast
    private func gotCoin() {
        popUntil = Date().addingTimeInterval(0.12); if !coinPop { withAnimation(Motion.of(.smooth(duration: 0.14))) { coinPop = true } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { [weak self] in guard let self, self.coinPop, Date() >= self.popUntil else { return }; withAnimation(Motion.of(.smooth(duration: 0.35))) { self.coinPop = false } }
    }
    func apply(_ h: HUDState) {
        if h.speed >= 2 { lastMoved = Date() } else if h.time == 0 { lastMoved = .distantPast }
        let roll = Date().timeIntervalSince(lastMoved) < 2; if moving != roll { withAnimation(Motion.of(.easeOut(duration: roll ? 0.2 : 0.4))) { moving = roll } }
        func set<T: Equatable>(_ k: ReferenceWritableKeyPath<HUDModel, T>, _ v: T) { if self[keyPath: k] != v { self[keyPath: k] = v } }
        if h.coins > coins && h.live { gotCoin() }; set(\.live, h.live); set(\.field, h.field); set(\.lap, h.lap); set(\.laps, h.laps); set(\.time, h.time); set(\.speed, Int(h.speed)); set(\.tank, h.tank); set(\.driftLevel, h.driftLevel); set(\.tankPaused, h.tankPaused); set(\.coins, h.coins); set(\.timeLeft, h.timeLeft); set(\.shield, h.shield); set(\.magnet, h.magnet); set(\.wrongWay, h.wrongWay); if charge != h.charge { let now = Date(); chargeFrom = h.charge <= charge || charge == 0 ? h.charge : chargeShown(at: now); /* a new drift starts afresh rather than sweeping back */ charge = h.charge; chargeAt = now }; dots = h.dots
        if place != h.place || order != h.order || boosting != h.boosting || drafting != h.drafting { withAnimation(Motion.of(.spring(duration: 0.4, bounce: 0.35))) { set(\.place, h.place); set(\.order, h.order); set(\.boosting, h.boosting); set(\.drafting, h.drafting) } }
    }
}

@Observable final class AppModel {
    var screen = Screen.home
    var save: Save
    var paused = false
    var settings = false { didSet { if !settings { askingReset = false } } }
    /// The "Reset the game?" question. It starts on Cancel.
    var askingReset = false
    var resetIndex = 0
    var curtain = true
    /// The first curtain shows the logo. This stays true until the next one closes, so nothing swaps while the first is still opening.
    var launching = true
    var homeIndex = 0
    var worldIndex = 0
    var eventIndex = 0
    var tab = GarageTab.racers
    var picks = [0, 0, 0, 0]   // one for each garage tab
    var pauseIndex = 0
    var popups: [Popup] = []
    var count: String?
    var banner: String?
    var outcome: Outcome?
    var hit = false
    var refused = 0
    /// Refusals for want of coins: these shake the wallet and the Unlock button.
    var short = 0
    var hints = false
    var soundNotice = false
    var controls = false
    var settingsIndex = 0
    /// Physical keys held right now, for the keyboard screen.
    var pressed: Set<UInt16> = []
    /// When R went down for a restart; the circle fills from it, so it never depends on an animation catching a view that has only just appeared.
    var restartSince: Date?
    var sandbox = false
    var fullTank = false
    var showRate = false
    var padName: String?
    /// True while a controller is what the player last used, so hints show its buttons.
    var padActive = false { didSet { if padActive != oldValue { syncTouch() } } }
    /// iPhone and iPad: true once a keyboard is what the player last used. Touching the screen turns it off again.
    var keyboardActive = !Device.touch { didSet { if keyboardActive != oldValue { syncTouch() } } }
    /// The touch controls are showing and driving: on a touch screen, until a controller or a keyboard is picked up.
    var touchActive: Bool { Device.touch && !padActive && !keyboardActive }
    /// Whether menus show which row is chosen: always with a mouse, keyboard or controller; with a finger nothing is chosen until it's tapped.
    var focusShown: Bool { !touchActive }
    /// A keyboard is attached: always on a Mac; on iPhone and iPad, as the system says.
    var keyboardAttached = !Device.touch
    private func syncTouch() { let on = touchActive, help = assisted; game.run { $0.autoGas = on; $0.steerAssist = help } }
    /// Steering assist: on by default where steering is by thumb.
    var assisted: Bool { save.assist ?? Device.touch }
    /// A controller's pedals: A and B, or the triggers.
    var padTriggers: Bool { save.padTriggers ?? false }
    func setPadTriggers(_ on: Bool) { guard on != padTriggers else { return }; save.padTriggers = on; onPadLayout?(); store() }
    /// Showing the race on the player's Discord profile: whether it's wanted, whether this build can, and how it's going.
    var discordOn: Bool { save.discord ?? false }
    var discordReady = false
    var discord = DiscordState.off
    func setDiscord(_ on: Bool) { save.discord = on; store() }
    /// Set by the controller code: names the buttons again.
    @ObservationIgnored var onPadLayout: (() -> Void)?
    func setAssist(_ on: Bool) { save.assist = on; syncTouch(); store() }
    /// The touch controls' options, and a way to change them that redraws the controls and saves.
    var touchPrefs: TouchPrefs { save.touch ?? TouchPrefs() }
    func setTouch(_ f: (inout TouchPrefs) -> Void) { var t = touchPrefs; f(&t); save.touch = t; store(); onTouchPrefs?() }
    /// Set by the iOS app: lays out the controls again and starts or stops tilt.
    var onTouchPrefs: (() -> Void)?
    /// Where the thumbs are, for drawing the touch controls.
    let touch = TouchState()
    /// iPhone and iPad: the screen's safe edges, in the interface's own points (it is scaled to fit small screens).
    var edges = EdgeInsets()
    /// A phone held sideways: the menus pack tighter.
    var compact = false
    /// How much the interface is scaled to fit the screen. 1 on the Mac.
    var uiScale: CGFloat = 1
    /// Every race readout, for the iPhone's haptics.
    @ObservationIgnored var onHUDState: (HUDState) -> Void = { _ in }
    /// The player crossed the finish line, for the iPhone's haptics.
    @ObservationIgnored var onFinish: () -> Void = {}
    var padSymbols: [Hint.Act: String] = [:]
    /// True during the guided first race.
    var lesson: LessonCard?
    var unlock: Unlock?
    /// A world that opened in the race just finished and hasn't been shown yet.
    @ObservationIgnored private var newWorld: Int?
    @ObservationIgnored private var teachNext = false
    /// Follows Reduce Motion in System Settings.
    var calm = false { didSet { Motion.calm = calm; let on = calm; game.run { $0.calm = on } } }
    var inRace: Bool { screen == .race || screen == .results }
    var pauseButton = false
    var fullScreen = false
    /// In full screen the title bar slides down over the content, so the top row sits a little lower.
    var topInset: CGFloat { fullScreen ? 16 : 0 }
    @ObservationIgnored var onPauseButton = false
    @ObservationIgnored private var pointer: CGPoint?
    /// True from a real mouse movement until the next key press or new menu, so a resting pointer never takes the highlight.
    @ObservationIgnored private var pointing = false
    @ObservationIgnored private var lastMove = Date.distantPast
    @ObservationIgnored private var noticeCount = 0
    /// Real progress, kept safe in memory while Sandbox is on.
    @ObservationIgnored private var real: Save?
    /// The volumes last applied, to tell a moved slider from one that was put back.
    @ObservationIgnored private var heard = (0.0, 0.0)
    @ObservationIgnored private var restartCount = 0
    @ObservationIgnored private var lastRepeat = 0.0
    /// Driving keys that are physically down, so a race can pick them up after a pause.
    @ObservationIgnored var stillHeld: () -> Set<Key> = { [] }
    let hud = HUDModel()
    @ObservationIgnored let game: Game
    @ObservationIgnored let sound: Sound?
    @ObservationIgnored let persist: Bool
    @ObservationIgnored weak var view: SCNView?
    @ObservationIgnored private var worlds: [Int: World]
    @ObservationIgnored private var loading: Int?

    var theme: Theme { Theme.all[worldIndex] }
    /// The logo and menus take the player's colors, not the map's.
    var tint: Color { Color(hex: Racer.all[tintRacer].tint) }
    var tint2: Color { Color(hex: Racer.all[tintRacer].tint2) }
    /// Whose menu colours are showing: in the garage, the racer you're looking at, locked or not; everywhere else, your own.
    private(set) var tintRacer = 0
    /// Moves the colours to whoever they should follow, with a gentle fade, so flipping through racers never flashes.
    func syncTint() { let r = screen == .garage ? picks[0] : save.racer; guard r != tintRacer else { return }; withAnimation(Motion.of(.easeInOut(duration: 0.45))) { tintRacer = r } }
    var event: EventSpec { EventSpec(world: worldIndex, kind: EventKind(rawValue: eventIndex)!) }
    /// The event being raced (or last raced): a free race isn't one of the menu's events.
    var racing = EventSpec(world: 0, kind: .race)

    init(save s: Save, sound: Sound?, persist: Bool) {
        save = s; worldIndex = s.world; self.sound = sound; self.persist = persist; tintRacer = s.racer; Toon.setLook(Look.saved(s.look))
        let w = World(Theme.all[s.world]); worlds = [s.world: w]
        game = Game(world: w, racer: Racer.all[s.racer], paint: Paint.all[s.paint], trail: Trail.all[s.trail], sound: sound)
        picks = [s.racer, s.kart ?? 0, s.paint, s.trail]
        game.onHUD = { [weak self] in self?.hud.apply($0); self?.onHUDState($0) }; game.onEvent = { [weak self] in self?.handle($0) }
        heard = (s.music, s.effects); equip(); sound?.volumes(music: s.music, effects: s.effects); sound?.mute(muted, fade: false); sound?.music(w.theme, racing: false)
        if muted { after(1.8) { [weak self] in self?.showSoundNotice() } } // so a silent launch explains itself
        syncTouch()
    }
    private func store() { if persist && !sandbox { save.write() } }
    private func after(_ s: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f) }

    // MARK: Worlds

    /// Builds the world off the main thread and compiles its shaders before it's shown.
    private func load(_ id: Int, _ done: @escaping (World) -> Void) {
        if let w = worlds[id] { done(w); return }
        loading = id
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let w = World(Theme.all[id])
            DispatchQueue.main.async { guard let self else { return }; let ready = { self.worlds[id] = w; done(w) }; if let v = self.view { v.prepare([w.root]) { _ in DispatchQueue.main.async(execute: ready) } } else { ready() } }
        }
    }
    private func browse() { let id = worldIndex; load(id) { [weak self] w in guard let self, self.worldIndex == id, self.screen != .race else { return }; self.game.run { $0.show(w) } } } // the scenery follows the choice; the music stays put until a race starts

    // MARK: Moving around
    // Menus are silent on purpose. Bluetooth headphones play a click about a quarter of a second late, which makes an instant menu feel slow.
    // Sounds are for things that happen: buying, unlocking, stars, and being refused.

    func go(_ s: Screen) {
        pointing = false; let leaving = screen
        withAnimation(Motion.of(.spring(duration: 0.32, bounce: 0.12))) { screen = s; settings = false }
        if leaving == .garage { unlock = nil; wearSaved() }
        if s == .worlds { eventIndex = save.nextEvent(in: worldIndex) }
        if s == .free { if !save.worldOpen(worldIndex) { worldIndex = save.world }; freePage = .world; freeRow = .laps; if free.drawn.map({ id in !drawings.contains { $0.id == id } }) == true { free.drawn = drawings.last?.id }; showFree() }
        let shot: MenuShot = s == .garage ? garageShot : s == .worlds || s == .free ? .flyby : .hero; game.run { $0.shot = shot }; syncTint()
    }
    func selectWorld(_ i: Int) { guard i != worldIndex, Theme.all.indices.contains(i) else { return }; withAnimation(Motion.of(.spring(duration: 0.26, bounce: 0.15))) { worldIndex = i; eventIndex = save.nextEvent(in: i) }; browse() }
    func selectEvent(_ i: Int) { guard i != eventIndex, (0..<3).contains(i) else { return }; withAnimation(Motion.of(.spring(duration: 0.14, bounce: 0))) { eventIndex = i } }
    private func refuse(coins: Bool = false) { sound?.play(.deny); withAnimation(Motion.of(.default)) { if coins { short += 1 } else { refused += 1 } } }

    func startEvent() {
        if (screen == .race || screen == .results), game.spec.kind == .free { begin(game.spec); return } // restarting a free race runs it again
        guard save.open(event) else { refuse(); return }
        save.world = worldIndex; store(); begin(event)
    }
    /// The minimap's shape: the track being raced, which for a drawn track isn't the world's own.
    var map: [V2] = []
    private func begin(_ e: EventSpec) {
        let ghost = save.ghosts[e.id] ?? []
        launching = false; withAnimation(Motion.of(.easeIn(duration: 0.4))) { curtain = true }
        after(0.45) { [self] in world(for: e) { [self] w in
            let teach = e.id == "0-0" && (teachNext || (save.taught != true && save.stars.isEmpty && save.bestTime.isEmpty && !sandbox)); teachNext = false
            popups = []; count = nil; banner = nil; outcome = nil; paused = false; finishing = false; lesson = teach ? LessonCard(step: .drive) : nil; newWorld = nil; unlock = nil; game.releaseAll(); hints = save.totalStars < 6 && !teach
            racing = e; map = w.theme.drawn ? w.track.outline : w.theme.outline; game.run { $0.start(e, on: w, ghost: ghost, teach: teach) }; screen = .race; for k in stillHeld() { game.press(k) }
            after(0.35) { [self] in withAnimation(Motion.of(.easeOut(duration: 0.6))) { curtain = false } }
        } }
    }
    /// From the Help menu: the first race again, with the lesson.
    func startLesson() { guard !curtain, !inRace else { return }; settings = false; controls = false; teachNext = true; worldIndex = 0; eventIndex = 0; startEvent() }
    func skipLesson() { guard lesson != nil else { return }; game.run { $0.endLesson() } }

    /// The picture of a controller button, when a controller is in use.
    func padSymbol(_ a: Hint.Act) -> String? { padActive ? padSymbols[a] : nil }

    // MARK: Celebrations

    private func show(_ u: Unlock) { sound?.play(.unlock); withAnimation(Motion.of(.easeOut(duration: 0.35))) { unlock = u }
        if u.kind != .world { game.run { $0.celebrate() }; after(3.4) { [weak self] in if self?.unlock == u { self?.dismissUnlock() } } } }
    func dismissUnlock() { guard let u = unlock else { return }; withAnimation(Motion.of(.easeOut(duration: 0.35))) { unlock = nil }; if u.kind != .world, screen == .garage { let shot = garageShot; game.run { $0.shot = shot } } }
    func visit(_ w: Int) { unlock = nil; worldIndex = w; eventIndex = 0; leaveRace() }
    /// Shows a newly opened world before moving on from the results. Returns true if it did.
    private func showNewWorld() -> Bool { guard let w = newWorld, screen == .results, unlock == nil else { return false }; newWorld = nil; show(Unlock(kind: .world, id: w)); return true }

    func restart() { paused = false; cancelRestart(); startEvent() }
    /// R sits next to the driving keys, so during a race it has to be held for half a second.
    private func holdRestart() {
        restartCount += 1; let n = restartCount; restartSince = .now
        after(0.5) { [weak self] in guard let self, self.restartCount == n, self.screen == .race, !self.paused, self.outcome == nil else { return }; self.restart() }
    }
    private func cancelRestart() { restartCount += 1; if restartSince != nil { withAnimation(Motion.of(.easeOut(duration: 0.15))) { restartSince = nil } } }
    func leaveRace() {
        if showNewWorld() { return }; launching = false; lesson = nil; let ran = game.spec.world, free = game.spec.kind == .free; withAnimation(Motion.of(.easeIn(duration: 0.35))) { curtain = true }
        after(0.4) { [self] in paused = false; outcome = nil; popups = []; banner = nil; count = nil; let t = theme; eventIndex = min(eventIndex, 2); game.run { $0.shot = .flyby; $0.park() }; sound?.duck(false); sound?.music(t, racing: false); screen = free ? .free : .worlds; if free { showFree() } else if worldIndex != ran { browse() }; after(0.25) { withAnimation(Motion.of(.easeOut(duration: 0.5))) { self.curtain = false } } }
    }
    /// After a result: the next event if it's open, otherwise the world map.
    var next: EventSpec? { let k = eventIndex + 1; if k < 3 { let e = EventSpec(world: worldIndex, kind: EventKind(rawValue: k)!); return save.open(e) ? e : nil }; return worldIndex + 1 < Theme.all.count && save.worldOpen(worldIndex + 1) ? EventSpec(world: worldIndex + 1, kind: .race) : nil }
    func playNext() { if showNewWorld() { return }; if game.spec.kind == .free { begin(game.spec); return }; if let n = next { worldIndex = n.world; eventIndex = n.kind.rawValue; startEvent() } else { leaveRace() } }
    /// Shows the pause button while the mouse is in use during a race, like the controls in a video player.
    func pointerMoved(_ p: CGPoint) {
        guard let last = pointer else { pointer = p; return }
        guard hypot(p.x - last.x, p.y - last.y) > 4 else { return } // a nudge of the desk is not a search for a button
        pointer = p; pointing = true; guard screen == .race, !paused, outcome == nil, !curtain else { return }
        lastMove = Date(); if !pauseButton { withAnimation(Motion.of(.easeOut(duration: 0.2))) { pauseButton = true }; fadePauseButton() }
    }
    private func fadePauseButton() {
        after(0.2) { [weak self] in guard let self else { return }
            if self.screen == .race, !self.paused, self.outcome == nil, self.onPauseButton || Date().timeIntervalSince(self.lastMove) < 2 { self.fadePauseButton(); return }
            self.onPauseButton = false; withAnimation(Motion.of(.easeOut(duration: 0.4))) { self.pauseButton = false }
        }
    }
    /// Between crossing the line and the results there's nothing to pause: Esc, losing focus or a controller leaving then would leave a pause menu over the results.
    private var finishing = false
    func setPaused(_ p: Bool) { guard screen == .race, outcome == nil, !curtain, !(p && finishing) else { return }; pointing = false; sound?.duck(p); pauseIndex = 0; withAnimation(Motion.of(.spring(duration: 0.22, bounce: 0.15))) { paused = p; settings = false; controls = false }; cancelRestart(); game.releaseAll(); if !p { for k in stillHeld() { game.press(k) } }; game.run { $0.setPaused(p) } }
    func setSettings(_ on: Bool) { pointing = false; if on { settingsIndex = 0 }; withAnimation(Motion.of(.spring(duration: 0.22, bounce: 0.15))) { settings = on; controls = false } }
    func setControls(_ on: Bool) { pointing = false; withAnimation(Motion.of(.spring(duration: 0.22, bounce: 0.15))) { controls = on; askingReset = false } }
    /// From the menu bar, at any time: a race pauses first.
    func openSettings() { guard !curtain, screen != .results else { return }; if screen == .race, !paused { setPaused(true) }; if controls { setControls(false) }; if !settings { setSettings(true) } }
    func openControls() { openSettings(); if settings, !controls { settingsIndex = SettingsRow.controls.rawValue; setControls(true) } }

    // MARK: Sandbox

    /// Everything open, on a copy of the save that never touches the disk. Only outside races, so a helped finish can't count.
    func setSandbox(_ on: Bool) {
        guard on != sandbox, !inRace else { return }
        withAnimation(Motion.of(.spring(duration: 0.4, bounce: 0.3))) {
            if on { real = save; sandbox = true; save.openEverything() }
            else if let s = real { // everything goes back exactly as it was, sound and display settings included
                save = s; real = nil; sandbox = false; fullTank = false; showRate = false; newWorld = nil; teachNext = false; game.run { $0.fullTank = false }
                heard = (s.music, s.effects); sound?.volumes(music: s.music, effects: s.effects); sound?.mute(muted)
            }
        }
        wearSaved(); if !save.worldOpen(worldIndex) { worldIndex = save.world; browse() }; eventIndex = save.nextEvent(in: worldIndex)
    }
    // MARK: Starting over

    var canReset: Bool { !inRace && !sandbox }
    func askReset() { guard settings, canReset else { refuse(); return }; pointing = false; resetIndex = 0; withAnimation(Motion.of(.spring(duration: 0.22, bounce: 0.15))) { askingReset = true } }
    func cancelReset() { pointing = false; withAnimation(Motion.of(.spring(duration: 0.22, bounce: 0.15))) { askingReset = false } }
    /// Erases all progress. Sound and control settings stay, because they belong to the device rather than the game being played.
    func resetGame() {
        guard askingReset, canReset else { return }; var s = Save(); s.music = save.music; s.effects = save.effects; s.muted = save.muted; s.assist = save.assist; s.padTriggers = save.padTriggers; s.discord = save.discord; s.touch = save.touch; s.fillMissions()
        save = s; store(); newWorld = nil; teachNext = false; tab = .racers; homeIndex = 0; worldIndex = 0; eventIndex = 0; wearSaved(); go(.home); browse()
    }
    func point(reset i: Int) { guard pointing, askingReset, resetIndex != i else { return }; resetIndex = i }

    /// Runs a testing tool and goes back to the race.
    /// Sandbox's race tools work from GO to the finish line; the panel greys them out at other times.
    var toolsLive: Bool { sandbox && screen == .race && outcome == nil && hud.live }
    func sandboxRun(_ f: @escaping (Game) -> Void) { guard toolsLive else { return }; if paused { setPaused(false) }; game.run { if $0.phase == .racing { f($0) } } }
    var muted: Bool { save.muted ?? false }
    func setMuted(_ on: Bool) { save.muted = on; sound?.mute(on); if !on { sound?.play(.click) }; store(); showSoundNotice() }
    private func showSoundNotice() {
        noticeCount += 1; let n = noticeCount; withAnimation(Motion.of(.spring(duration: 0.35, bounce: 0.3))) { soundNotice = true }
        after(1.6) { [weak self] in guard let self, self.noticeCount == n else { return }; withAnimation(Motion.of(.easeOut(duration: 0.3))) { self.soundNotice = false } }
    }
    /// Moving a slider while muted turns the sound back on, as the volume keys do on a Mac.
    func volumesChanged() { guard heard != (save.music, save.effects) else { return }; heard = (save.music, save.effects); if muted { setMuted(false) }; sound?.volumes(music: save.music, effects: save.effects); store() }
    var look: Look { Look.saved(save.look) }
    /// Every material, the camera and the pictures change together, at once.
    func setLook(_ id: Int) { let n = Look.all.count, l = Look.all[(id % n + n) % n]; guard l != look else { return }; save.look = l.id; store(); Toon.setLook(l); Art.clear(); game.run { $0.rig.dress($0.world.theme) }; sound?.play(.click) }

    // MARK: Garage

    func equip() { let r = Racer.all[picks[0]], c = Chassis.all[picks[1]], p = Paint.all[picks[2]], t = Trail.all[picks[3]]; game.run { $0.setPlayer(r, p, t, chassis: c) } }
    /// Back to what the player owns and uses, after trying things on.
    private func wearSaved() { picks = [save.racer, save.kart ?? 0, save.paint, save.trail]; equip(); syncTint() }
    func pick(_ i: Int) { let n = [Racer.all.count, Chassis.all.count, Paint.all.count, Trail.all.count][tab.rawValue]; let j = (i + n) % n; guard j != picks[tab.rawValue] else { return }; withAnimation(Motion.of(.spring(duration: 0.14, bounce: 0.15))) { picks[tab.rawValue] = j }
        if owned { confirmPick() }; equip(); syncTint() }
    /// The arrows and the stick move through the grid as it's drawn, and stop at its edges. A short last row is reached from any column.
    func pickMove(_ k: Key) {
        let n = [Racer.all.count, Chassis.all.count, Paint.all.count, Trail.all.count][tab.rawValue], i = picks[tab.rawValue], c = tab.columns
        switch k { case .left: if i > 0 { pick(i - 1) }; case .right: if i + 1 < n { pick(i + 1) }; case .up: if i >= c { pick(i - c) }; case .down: if i/c < (n - 1)/c { pick(min(n - 1, i + c)) }; default: break }
    }
    /// Q and E, or the shoulder buttons: the tab, page or world beside this one.
    func turn(_ d: Int) {
        switch screen { case .garage: setTab(GarageTab(rawValue: (tab.rawValue + d + 4) % 4)!); case .free: if !drawing, let p = FreePage(rawValue: freePage.rawValue + d) { showFreePage(p) }; case .worlds: selectWorld(worldIndex + d); default: break }
    }
    func setTab(_ t: GarageTab) { guard t != tab else { return }; withAnimation(Motion.of(.spring(duration: 0.2, bounce: 0.15))) { tab = t }; let shot = garageShot; game.run { $0.shot = shot } }
    /// Trails are shown from behind, streaming. Everything else goes on the turntable.
    private var garageShot: MenuShot { tab == .trails ? .trail : .garage }
    var owned: Bool { let i = picks[tab.rawValue]; switch tab { case .racers: return save.racers.contains(i); case .karts: return save.kartsOwned.contains(i); case .paint: return save.paints.contains(i); case .trails: return save.trails.contains(i) } }
    var price: Int { let i = picks[tab.rawValue]; switch tab { case .racers: return Racer.all[i].price; case .karts: return Chassis.all[i].price; case .paint: return Paint.all[i].price; case .trails: return Trail.all[i].price } }
    func confirmPick() {
        let i = picks[tab.rawValue]; var bought = false
        if !owned {
            guard sandbox || save.coins >= price else { refuse(coins: true); return }
            withAnimation(Motion.of(.spring(duration: 0.5, bounce: 0.4))) { if !sandbox { save.coins -= price }; switch tab { case .racers: save.racers.insert(i); case .karts: save.karts = save.kartsOwned.union([i]); case .paint: save.paints.insert(i); case .trails: save.trails.insert(i) } }; bought = true
        }
        switch tab { case .racers: save.racer = i; case .karts: save.kart = i; case .paint: save.paint = i; case .trails: save.trail = i }; syncTint()
        equip(); store(); if bought { tab == .racers ? show(Unlock(kind: .racer, id: i)) : tab == .karts ? show(Unlock(kind: .kart, id: i)) : sound?.play(.buy) }
    }

    // MARK: From the race

    func handle(_ e: GameEvent) {
        switch e {
        case .count(let n): withAnimation(Motion.of(.spring(duration: 0.35, bounce: 0.5))) { count = "\(n)" }
        case .go: withAnimation(Motion.of(.spring(duration: 0.3, bounce: 0.5))) { count = "GO"; hints = false }; after(0.8) { withAnimation(Motion.of(.easeOut(duration: 0.3))) { self.count = nil } }
        case .popup(let t, let s):
            // The same message twice never stacks: the one showing bounces and stays a little longer
            if let i = popups.firstIndex(where: { $0.text == t }) { popups[i].stamp += 1; withAnimation(Motion.of(.spring(duration: 0.3, bounce: 0.5))) { popups[i].bumps += 1 }; expire(popups[i]) }
            else { let p = Popup(text: t, symbol: s); withAnimation(Motion.of(.spring(duration: 0.45, bounce: 0.3))) { popups.append(p); if popups.count > 3 { popups.removeFirst() } }; expire(p) }
        case .lap(let n, let last): let t = last ? "Final lap" : "Lap \(n)"; withAnimation(Motion.of(.spring(duration: 0.5, bounce: 0.4))) { banner = t }; after(1.6) { withAnimation(Motion.of(.easeIn(duration: 0.3))) { if self.banner == t { self.banner = nil } } }
        case .coin: break
        case .hit: hit = true; after(0.12) { withAnimation(Motion.of(.easeOut(duration: 0.6))) { self.hit = false } }
        case .finished(var o, let ghost):
            finishing = true; onFinish(); save.apply(&o, ghost: ghost); recordLap(&o); store(); withAnimation(Motion.of(.spring(duration: 0.5, bounce: 0.4))) { banner = "Finish"; popups = [] }
            after(1.7) { [self] in guard screen == .race else { return }; if paused { sound?.duck(false); game.run { $0.setPaused(false) } }; finishing = false; withAnimation(Motion.of(.spring(duration: 0.7, bounce: 0.2))) { banner = nil; outcome = o; screen = .results; paused = false; settings = false; controls = false }; newWorld = o.unlocked.flatMap { n in Theme.all.firstIndex { $0.name == n } }; after(1.4 + Double(o.stars)*0.35 + 1.2) { [weak self] in if self?.outcome?.unlocked == o.unlocked { _ = self?.showNewWorld() } } }
        case .paused: setPaused(true)
        case .lesson(let c): withAnimation(Motion.of(.easeOut(duration: 0.25))) { lesson = c }; if c == nil && save.taught != true { save.taught = true; store() }
        }
    }

    // MARK: Free race

    var free = FreeRace()
    /// Free race comes in three pages: the world, then the track, then the laps and rivals. Confirm goes on to the next, back goes to the one before.
    private(set) var freePage = FreePage.world
    /// The row the arrows change on the last page. The other pages are one line of cards, where the lit card is the choice.
    var freeRow = FreeRow.laps
    /// True while a drawing's name is being typed, so letters go to the box and not to the game.
    var typing = false
    /// Worlds you've opened: free races come only in these.
    var openWorlds: [Int] { Theme.all.indices.filter(save.worldOpen) }
    var drawings: [DrawnTrack] { save.drawn ?? [] }
    var drawingChosen: DrawnTrack? { free.drawn.flatMap { id in drawings.first { $0.id == id } } }
    /// Left and right on the worlds and tracks: the next card along, chosen at once and shown behind. The last track card is a new drawing.
    func freeMove(_ d: Int) {
        func next(_ i: Int, _ n: Int) -> Int { min(n - 1, max(0, i + d)) } // a line of cards stops at its ends, as on the worlds screen
        switch freePage {
        case .world: let o = openWorlds, w = o[next(o.firstIndex(of: worldIndex) ?? 0, o.count)]; guard w != worldIndex else { return }; withAnimation(Motion.of(.spring(duration: 0.2, bounce: 0.1))) { worldIndex = w }
        case .track: let ids: [UUID?] = drawings.map(\.id) + [nil], n = ids.count + 1, was = free.draw ? 1 + (ids.firstIndex(of: free.drawn) ?? 0) : 0, i = next(was, n); guard i != was else { return }
            withAnimation(Motion.of(.spring(duration: 0.2, bounce: 0.1))) { free.draw = i > 0; if i > 0 { free.drawn = ids[i - 1] } }
        case .race: freeStep(freeRow, d); return
        }
        sound?.play(.click); showFree()
    }
    /// More or less of a row on the last page. Both rows show every choice, so they stop at their ends.
    func freeStep(_ r: FreeRow, _ d: Int) {
        let was = free
        switch r {
        case .laps: free.laps = min(FreeRace.lapRange.upperBound, max(FreeRace.lapRange.lowerBound, free.laps + d))
        case .rivals: free.rivals = FreeRace.Rivals(rawValue: min(FreeRace.Rivals.allCases.count - 1, max(0, free.rivals.rawValue + d)))!
        }
        if free != was { sound?.play(.click) }
    }
    func showFreePage(_ p: FreePage) { guard p != freePage else { return }; withAnimation(Motion.of(.spring(duration: 0.3, bounce: 0.12))) { freePage = p } }
    /// Esc, B and the back button: the page before, and from the first one, home.
    func freeBack() { if let p = FreePage(rawValue: freePage.rawValue - 1) { showFreePage(p) } else { go(.home) } }
    /// The new drawing's card is the one lit.
    var freeDrawNew: Bool { free.draw && drawingChosen == nil }
    /// A world's card: picks it and goes on to the tracks.
    func freeWorld(_ w: Int) { guard save.worldOpen(w) else { refuse(); return }
        if w != worldIndex { withAnimation(Motion.of(.spring(duration: 0.2, bounce: 0.1))) { worldIndex = w }; sound?.play(.click); showFree() }; showFreePage(.track) }
    /// A track's card: the world's own (nil) or a drawing. Goes on to the laps and rivals, unless the drawing doesn't fit this world.
    func freeTrack(_ d: UUID?) {
        if (d == nil && free.draw) || (d != nil && (!free.draw || free.drawn != d)) { withAnimation(Motion.of(.spring(duration: 0.2, bounce: 0.1))) { free.draw = d != nil; if let d { free.drawn = d } }; sound?.play(.click); showFree() }
        if let d, case .no = fit(d, worldIndex) { return }; showFreePage(.race) }
    /// Return, Space or A on the Free race screen: on to the next page, and from the last one, the race.
    func freeConfirm() {
        switch freePage {
        case .world: showFreePage(.track)
        case .track: if freeDrawNew { openDrawing() } else if let d = drawingChosen, free.draw, case .no = fit(d.id, worldIndex) { refuse() } else { showFreePage(.race) }
        case .race: startFree()
        }
    }
    func startFree() {
        guard !curtain, save.worldOpen(worldIndex) else { refuse(); return }
        if free.draw { guard let d = drawingChosen else { openDrawing(); return }; guard case .fits = fit(d.id, worldIndex) else { refuse(); return } }
        typing = false; begin(EventSpec(world: worldIndex, kind: .free, free: free))
    }
    /// Shows the chosen track behind the menu: the world's original, or the drawing fitted to it, built in the background.
    private func showFree() {
        guard free.draw, let d = drawingChosen else { browse(); return }
        checkFits(d); let w = worldIndex
        loadDrawn(d, w) { [weak self] world in guard let self, self.screen == .free, self.free.draw, self.free.drawn == d.id, self.worldIndex == w else { return }; self.game.run { $0.show(world) } }
    }
    private func world(for e: EventSpec, _ done: @escaping (World) -> Void) {
        if e.kind == .free, e.free?.draw == true, let id = e.free?.drawn, let d = drawings.first(where: { $0.id == id }) { loadDrawn(d, e.world, done) } else { load(e.world, done) }
    }

    // MARK: Drawn tracks

    enum FitState: Equatable { case checking, fits, no(String) }
    /// Whether each drawing fits each world, found in the background. Keyed "drawing id, world".
    private(set) var fits: [String: FitState] = [:]
    @ObservationIgnored private var fitted: [String: Theme] = [:]
    @ObservationIgnored private var built: [String: World] = [:]
    func fit(_ id: UUID, _ world: Int) -> FitState { fits["\(id) \(world)"] ?? .checking }
    private func checkFits(_ d: DrawnTrack) {
        let todo = Theme.all.indices.filter { fits["\(d.id) \($0)"] == nil }; guard !todo.isEmpty else { return }
        for w in todo { fits["\(d.id) \(w)"] = .checking }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = todo.map { ($0, Fit.theme(d.points, world: $0)) }
            DispatchQueue.main.async { guard let self else { return }
                for (w, r) in found { let k = "\(d.id) \(w)"; switch r { case .success(let t): self.fitted[k] = t; self.fits[k] = .fits; case .failure(let p): self.fits[k] = .no(p.text) } }
                if self.screen == .free, self.free.drawn == d.id { self.showFree() } }
        }
    }
    private func loadDrawn(_ d: DrawnTrack, _ world: Int, _ done: @escaping (World) -> Void) {
        let k = "\(d.id) \(world)"
        if let w = built[k] { done(w); return }
        guard let t = fitted[k] else { return } // not checked yet, or doesn't fit: shown once the check is done
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let w = World(t)
            DispatchQueue.main.async { guard let self else { return }; let ready = { if self.built.count > 3 { self.built = [:] }; self.built[k] = w; done(w) }; if let v = self.view { v.prepare([w.root]) { _ in DispatchQueue.main.async(execute: ready) } } else { ready() } }
        }
    }

    /// The drawing canvas: open, the strokes so far, and what's wrong with them after Done.
    var drawing = false
    var strokes: [[SIMD2<Float>]] = []
    var drawProblem: Fit.Problem?
    var drawBusy = false
    func openDrawing() { guard !curtain else { return }; strokes = []; drawProblem = nil; drawBusy = false; withAnimation(Motion.of(.spring(duration: 0.35, bounce: 0.15))) { drawing = true }; sound?.play(.click) }
    func closeDrawing() { withAnimation(Motion.of(.easeOut(duration: 0.25))) { drawing = false }; typing = false }
    func stroke(_ p: SIMD2<Float>, new: Bool) {
        let p = simd_clamp(p, SIMD2(0, 0), SIMD2(1, 1)); drawProblem = nil
        if new || strokes.isEmpty { strokes.append([p]) } else if simd_distance(strokes[strokes.count - 1].last!, p) > 0.004 { strokes[strokes.count - 1].append(p) }
    }
    func undoStroke() { if !strokes.isEmpty { strokes.removeLast() }; drawProblem = nil }
    func clearStrokes() { strokes = []; drawProblem = nil }
    /// Done: keep the drawing if it fits at least one open world, otherwise say why, and where.
    func finishDrawing() {
        guard !drawBusy else { return }; let pts = strokes.flatMap { $0 }, worlds = openWorlds, here = worldIndex; drawBusy = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = worlds.map { ($0, Fit.theme(pts, world: $0)) }
            DispatchQueue.main.async { guard let self else { return }; self.drawBusy = false
                guard let ok = found.first(where: { if case .success = $0.1 { return true }; return false }) else {
                    if case .failure(let p) = (found.first { $0.0 == here } ?? found[0]).1 { withAnimation(Motion.of(.spring(duration: 0.3, bounce: 0.3))) { self.drawProblem = p } }; self.sound?.play(.deny); return }
                let used = Set(self.drawings.map(\.name)), n = (1...).first { !used.contains("My track \($0)") }!
                let d = DrawnTrack(name: "My track \(n)", points: pts); self.save.drawn = self.drawings + [d]; self.store()
                for (w, r) in found { let k = "\(d.id) \(w)"; switch r { case .success(let t): self.fitted[k] = t; self.fits[k] = .fits; case .failure(let p): self.fits[k] = .no(p.text) } }
                withAnimation(Motion.of(.spring(duration: 0.3, bounce: 0.15))) { self.free.draw = true; self.free.drawn = d.id; if self.fit(d.id, here) != .fits { self.worldIndex = ok.0 } }
                self.sound?.play(.buy); self.closeDrawing(); self.freeRow = .laps; self.showFreePage(self.fit(d.id, self.worldIndex) == .fits ? .race : .track); self.showFree() // drawn: on to the laps and rivals
            }
        }
    }
    func renameDrawing(_ id: UUID, _ name: String) {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, let i = save.drawn?.firstIndex(where: { $0.id == id }) else { return }
        save.drawn![i].name = String(t.prefix(28)); store()
    }
    func deleteDrawing(_ id: UUID) {
        save.drawn?.removeAll { $0.id == id }; store(); sound?.play(.click)
        withAnimation(Motion.of(.spring(duration: 0.25, bounce: 0.1))) { if free.drawn == id { free.drawn = drawings.last?.id } }; showFree()
    }
    /// After a race on a drawing: its best lap in that world.
    private func recordLap(_ o: inout Outcome) {
        guard o.spec.kind == .free, let id = o.spec.free?.drawn, o.spec.free?.draw == true, let lap = o.laps.min(), let i = save.drawn?.firstIndex(where: { $0.id == id }) else { return }
        let k = "\(o.spec.world)"; if lap < save.drawn![i].best[k] ?? .infinity { save.drawn![i].best[k] = lap; o.isBest = true }
    }

    private func expire(_ p: Popup) { after(1.5) { withAnimation(Motion.of(.easeOut(duration: 0.3))) { self.popups.removeAll { $0.id == p.id && $0.stamp == p.stamp } } } }

    // MARK: Keyboard

    /// Returns true when the key was used.
    func key(_ k: Key, down: Bool) -> Bool {
        if typing { return false } // the name box has the keyboard
        if down { pointing = false }
        if controls { if down && k == .back { setControls(false) }; return true } // keys only light up here
        if k == .mute { if down { setMuted(!muted) }; return true }
        if screen == .race && !paused && outcome == nil {
            if k == .back { if down { setPaused(true) }; return true }
            if k == .confirm, lesson != nil { if down { skipLesson() }; return true }
            if k == .prev || k == .next { return true }
            if k == .restart { down ? holdRestart() : cancelRestart(); return true }
            down ? game.press(k) : game.release(k); return true
        }
        guard down, !curtain else { return true }
        let yes = k == .confirm || k == .boost
        if let u = unlock { if u.kind == .world && yes { visit(u.id) } else if u.kind != .world || k == .back { dismissUnlock() }; return true }
        if askingReset { switch k { case .left, .right, .up, .down: resetIndex = 1 - resetIndex; case .back: cancelReset(); default: if yes { resetIndex == 1 ? resetGame() : cancelReset() } }; return true }
        if settings { settingsKey(k, yes); return true }
        if paused { switch k { case .up: pauseIndex = (pauseIndex + 3) % 4; case .down: pauseIndex = (pauseIndex + 1) % 4; case .back: setPaused(false); case .restart: restart(); default: if yes { pauseAction(pauseIndex) } }; return true }
        if k == .prev || k == .next { turn(k == .next ? 1 : -1); return true }
        switch screen {
        case .home: if k == .up { homeIndex = (homeIndex + 3) % 4 } else if k == .down { homeIndex = (homeIndex + 1) % 4 } else if compact && k == .right { homeIndex = 0 } else if compact && k == .left && homeIndex == 0 { homeIndex = 1 } else if yes { homeAction(homeIndex) } // on a phone Race stands on the right, apart
        case .free: if drawing { if k == .back { closeDrawing() } else if yes { finishDrawing() }; break }
            switch k { case .up: freeRow = .laps; case .down: if freePage == .race { freeRow = .rivals }; case .left, .right: freeMove(k == .left ? -1 : 1); case .back: freeBack(); default: if yes { freeConfirm() } }
        case .worlds: switch k { case .left: selectWorld(worldIndex - 1); case .right: selectWorld(worldIndex + 1); case .up: selectEvent(eventIndex - 1); case .down: selectEvent(eventIndex + 1); case .back: go(.home); default: if yes { startEvent() } }
        case .garage: switch k { case .left, .right, .up, .down: pickMove(k); case .back: go(.home); default: if yes { confirmPick() } }
        case .results: if yes { playNext() } else if k == .restart { startEvent() } else if k == .back { leaveRace() }
        case .race: break
        }
        return true
    }
    /// Holding an arrow in a menu keeps moving, about eight steps a second at most. Switches and questions take one press at a time.
    func keyRepeat(_ k: Key) {
        guard [.up, .down, .left, .right].contains(k), !controls, !askingReset, unlock == nil, screen != .race || paused, CACurrentMediaTime() - lastRepeat > 0.12 else { return }
        if settings, k == .left || k == .right, ![SettingsRow.music, .effects].contains(SettingsRow(rawValue: settingsIndex)!) { return }
        lastRepeat = CACurrentMediaTime(); _ = key(k, down: true)
    }
    /// The rows showing: the controller's own only while one is connected, and Discord's only where it can work.
    var settingsRows: [SettingsRow] { SettingsRow.allCases.filter { ($0 != .pedals || padName != nil) && ($0 != .discord || discordReady) } }
    private func settingsKey(_ k: Key, _ yes: Bool) {
        let rows = settingsRows, n = rows.count, r = SettingsRow(rawValue: settingsIndex)!, at = rows.firstIndex(of: r) ?? 0
        func slide(_ p: WritableKeyPath<Save, Double>) { let d = k == .left ? -0.1 : k == .right ? 0.1 : 0; if d != 0 { save[keyPath: p] = min(1, max(0, save[keyPath: p] + d)); if p == \.effects { sound?.play(.click) } } }
        switch k {
        case .back: setSettings(false)
        case .up: settingsIndex = rows[(at + n - 1) % n].rawValue
        case .down: settingsIndex = rows[(at + 1) % n].rawValue
        default:
            let flip = yes || k == .left || k == .right; guard flip else { return }
            switch r { case .mute: setMuted(!muted); case .music: slide(\.music); case .effects: slide(\.effects); case .pedals: if padName != nil { setPadTriggers(!padTriggers) }; case .assist: setAssist(!assisted); case .discord: setDiscord(!discordOn); case .look: setLook(look.id + (k == .left ? -1 : 1))
            case .controls: if yes || k == .right { setControls(true) }
            case .sandbox: if inRace { refuse() } else { setSandbox(!sandbox) }
            case .reset: if yes || k == .right { askReset() } }
        }
    }
    func point(settings i: Int) { guard pointing, settings, !controls, !askingReset, settingsIndex != i else { return }; settingsIndex = i }
    func homeAction(_ i: Int) { homeIndex = i; switch i { case 0: go(.worlds); case 1: go(.free); case 2: go(.garage); default: setSettings(true) } }
    /// Pointing at a menu row moves the same highlight the arrow keys do.
    func point(free r: FreeRow) { guard pointing, screen == .free, !settings, !curtain, !drawing, freeRow != r else { return }; freeRow = r }
    func point(home i: Int) { guard pointing, screen == .home, !settings, !curtain, homeIndex != i else { return }; homeIndex = i }
    func point(pause i: Int) { guard pointing, paused, !settings, !curtain, pauseIndex != i else { return }; pauseIndex = i }
    func pauseAction(_ i: Int) { pauseIndex = i; switch i { case 0: setPaused(false); case 1: restart(); case 2: setSettings(true); default: leaveRace() } }
}
