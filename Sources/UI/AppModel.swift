import SwiftUI
import SceneKit

enum Screen { case home, worlds, garage, race, results }
enum GarageTab: Int, CaseIterable { case racers, paint, trails, upgrades
    var title: String { ["Racers", "Paint", "Trails", "Upgrades"][rawValue] }
    var symbol: String { ["person.2.fill", "paintbrush.fill", "sparkles", "wrench.and.screwdriver.fill"][rawValue] } }
struct Popup: Identifiable, Equatable {
    let id: UUID
    let text: String
    let symbol: String
    init(text: String, symbol: String) { id = UUID(); self.text = text; self.symbol = symbol }
}
struct Upgrade { let name: String, detail: String, symbol: String
    static let all = [Upgrade(name: "Engine", detail: "Higher top speed, quicker pull", symbol: "engine.combustion.fill"), Upgrade(name: "Tyres", detail: "Sharper steering and drifts", symbol: "circle.circle.fill"), Upgrade(name: "Boost tank", detail: "Boost lasts longer", symbol: "flame.fill")] }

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
    var drift = 0
    var drafting = false
    var wrongWay = false
    var dots: [HUDState.Dot] = []
    var order: [Int] = []
    func apply(_ h: HUDState) {
        func set<T: Equatable>(_ k: ReferenceWritableKeyPath<HUDModel, T>, _ v: T) { if self[keyPath: k] != v { self[keyPath: k] = v } }
        set(\.field, h.field); set(\.lap, h.lap); set(\.laps, h.laps); set(\.time, h.time); set(\.speed, Int(h.speed)); set(\.tank, h.tank); set(\.coins, h.coins); set(\.timeLeft, h.timeLeft); set(\.shield, h.shield); set(\.magnet, h.magnet); set(\.wrongWay, h.wrongWay); dots = h.dots
        if place != h.place || order != h.order || boosting != h.boosting || drift != h.driftLevel || drafting != h.drafting { withAnimation(.spring(duration: 0.4, bounce: 0.35)) { set(\.place, h.place); set(\.order, h.order); set(\.boosting, h.boosting); set(\.drift, h.driftLevel); set(\.drafting, h.drafting) } }
    }
}

@Observable final class AppModel {
    var screen = Screen.home
    var save: Save
    var paused = false
    var settings = false
    var curtain = true
    var homeIndex = 0
    var worldIndex = 0
    var eventIndex = 0
    var tab = GarageTab.racers
    var picks = [0, 0, 0, 0]
    var pauseIndex = 0
    var popups: [Popup] = []
    var count: String?
    var banner: String?
    var outcome: Outcome?
    var hit = false
    var refused = 0
    var hints = false
    let hud = HUDModel()
    @ObservationIgnored let game: Game
    @ObservationIgnored let sound: Sound?
    @ObservationIgnored let persist: Bool
    @ObservationIgnored weak var view: SCNView?
    @ObservationIgnored private var worlds: [Int: World]
    @ObservationIgnored private var loading: Int?

    var theme: Theme { Theme.all[worldIndex] }
    var tint: Color { Color(hex: theme.accent) }
    var tint2: Color { Color(hex: theme.accent2) }
    var event: EventSpec { EventSpec(world: worldIndex, kind: EventKind(rawValue: eventIndex)!) }

    init(save s: Save, sound: Sound?, persist: Bool) {
        save = s; worldIndex = s.world; self.sound = sound; self.persist = persist
        let w = World(Theme.all[s.world]); worlds = [s.world: w]
        game = Game(world: w, racer: Racer.all[s.racer], paint: Paint.all[s.paint], trail: Trail.all[s.trail], sound: sound)
        picks = [s.racer, s.paint, s.trail, 0]
        game.onHUD = { [weak self] in self?.hud.apply($0) }; game.onEvent = { [weak self] in self?.handle($0) }
        equip(); sound?.volumes(music: s.music, effects: s.effects); sound?.music(w.theme, racing: false)
    }
    private func store() { if persist { save.write() } }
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
    private func browse() { let id = worldIndex; load(id) { [weak self] w in guard let self, self.worldIndex == id, self.screen != .race else { return }; self.game.run { $0.show(w) }; self.sound?.music(w.theme, racing: false) } }

    // MARK: Moving around

    func go(_ s: Screen) {
        sound?.play(.click); let leaving = screen
        withAnimation(.spring(duration: 0.6, bounce: 0.18)) { screen = s; settings = false }
        if leaving == .garage { picks = [save.racer, save.paint, save.trail, picks[3]]; equip() }
        if s == .worlds { eventIndex = (0..<3).last { save.open(EventSpec(world: worldIndex, kind: EventKind(rawValue: $0)!)) } ?? 0 }
        let shot: MenuShot = s == .garage ? .garage : s == .worlds ? .flyby : .hero; game.run { $0.shot = shot }
    }
    func selectWorld(_ i: Int) { guard i != worldIndex, Theme.all.indices.contains(i) else { return }; sound?.play(.move); withAnimation(.spring(duration: 0.5, bounce: 0.25)) { worldIndex = i; eventIndex = 0 }; browse() }
    func selectEvent(_ i: Int) { guard i != eventIndex, (0..<3).contains(i) else { return }; sound?.play(.move); withAnimation(.spring(duration: 0.4, bounce: 0.25)) { eventIndex = i } }
    private func refuse() { sound?.play(.deny); withAnimation(.default) { refused += 1 } }

    func startEvent() {
        guard save.open(event) else { refuse(); return }
        sound?.play(.click); save.world = worldIndex; store(); let e = event, ghost = save.ghosts[e.id] ?? []
        withAnimation(.easeIn(duration: 0.4)) { curtain = true }
        after(0.45) { [self] in load(e.world) { [self] w in
            popups = []; count = nil; banner = nil; outcome = nil; paused = false; game.releaseAll(); hints = save.totalStars < 6
            game.run { $0.start(e, on: w, ghost: ghost) }; screen = .race
            after(0.35) { [self] in withAnimation(.easeOut(duration: 0.6)) { curtain = false } }
        } }
    }
    func restart() { paused = false; startEvent() }
    func leaveRace() {
        withAnimation(.easeIn(duration: 0.35)) { curtain = true }
        after(0.4) { [self] in paused = false; outcome = nil; popups = []; banner = nil; count = nil; let t = theme; eventIndex = min(eventIndex, 2); game.run { $0.shot = .flyby; $0.park() }; sound?.duck(false); sound?.music(t, racing: false); screen = .worlds; after(0.25) { withAnimation(.easeOut(duration: 0.5)) { self.curtain = false } } }
    }
    /// After a result: the next event if it's open, otherwise the world map.
    var next: EventSpec? { let k = eventIndex + 1; if k < 3 { let e = EventSpec(world: worldIndex, kind: EventKind(rawValue: k)!); return save.open(e) ? e : nil }; return worldIndex + 1 < Theme.all.count && save.worldOpen(worldIndex + 1) ? EventSpec(world: worldIndex + 1, kind: .race) : nil }
    func playNext() { if let n = next { worldIndex = n.world; eventIndex = n.kind.rawValue; startEvent() } else { leaveRace() } }
    func setPaused(_ p: Bool) { guard screen == .race, outcome == nil, !curtain else { return }; sound?.play(.click); sound?.duck(p); pauseIndex = 0; withAnimation(.spring(duration: 0.4, bounce: 0.2)) { paused = p; settings = false }; game.releaseAll(); game.run { $0.setPaused(p) } }
    func setSettings(_ on: Bool) { sound?.play(.click); withAnimation(.spring(duration: 0.4, bounce: 0.2)) { settings = on } }
    func volumesChanged() { sound?.volumes(music: save.music, effects: save.effects); store() }
    func frameRateChanged() { view?.preferredFramesPerSecond = save.smooth ? 120 : 60; store() }

    // MARK: Garage

    func equip() { let r = Racer.all[picks[0]], p = Paint.all[picks[1]], t = Trail.all[picks[2]], u = save.upgrades; game.run { $0.setPlayer(r, p, t, u) } }
    func pick(_ i: Int) { let n = [Racer.all.count, Paint.all.count, Trail.all.count, 3][tab.rawValue]; let j = (i + n) % n; guard j != picks[tab.rawValue] else { return }; sound?.play(.move); withAnimation(.spring(duration: 0.35, bounce: 0.3)) { picks[tab.rawValue] = j }
        if tab != .upgrades { if owned { confirmPick(silent: true) }; equip() } }
    func setTab(_ t: GarageTab) { guard t != tab else { return }; sound?.play(.move); withAnimation(.spring(duration: 0.4, bounce: 0.2)) { tab = t } }
    var owned: Bool { let i = picks[tab.rawValue]; switch tab { case .racers: return save.racers.contains(i); case .paint: return save.paints.contains(i); case .trails: return save.trails.contains(i); case .upgrades: return save.upgrades[i] >= 5 } }
    var price: Int { let i = picks[tab.rawValue]; switch tab { case .racers: return Racer.all[i].price; case .paint: return Paint.all[i].price; case .trails: return Trail.all[i].price; case .upgrades: return save.upgrades[i] >= 5 ? 0 : Save.upgradeCosts[save.upgrades[i]] } }
    func confirmPick(silent: Bool = false) {
        let i = picks[tab.rawValue]
        if !owned {
            guard save.coins >= price else { refuse(); return }
            withAnimation(.spring(duration: 0.5, bounce: 0.4)) { save.coins -= price; switch tab { case .racers: save.racers.insert(i); case .paint: save.paints.insert(i); case .trails: save.trails.insert(i); case .upgrades: save.upgrades[i] += 1 } }; sound?.play(.buy)
        } else if !silent { sound?.play(.click) }
        switch tab { case .racers: save.racer = i; case .paint: save.paint = i; case .trails: save.trail = i; case .upgrades: break }
        equip(); store()
    }

    // MARK: From the race

    private func handle(_ e: GameEvent) {
        switch e {
        case .count(let n): withAnimation(.spring(duration: 0.35, bounce: 0.5)) { count = "\(n)" }
        case .go: withAnimation(.spring(duration: 0.3, bounce: 0.5)) { count = "GO"; hints = false }; after(0.8) { withAnimation(.easeOut(duration: 0.3)) { self.count = nil } }
        case .popup(let t, let s): let p = Popup(text: t, symbol: s); withAnimation(.spring(duration: 0.45, bounce: 0.4)) { popups.append(p); if popups.count > 3 { popups.removeFirst() } }; after(1.5) { withAnimation(.easeOut(duration: 0.3)) { self.popups.removeAll { $0 == p } } }
        case .lap(let n, let last): let t = last ? "Final lap" : "Lap \(n)"; withAnimation(.spring(duration: 0.5, bounce: 0.4)) { banner = t }; after(1.6) { withAnimation(.easeIn(duration: 0.3)) { if self.banner == t { self.banner = nil } } }
        case .coin: break
        case .hit: hit = true; after(0.12) { withAnimation(.easeOut(duration: 0.6)) { self.hit = false } }
        case .finished(var o, let ghost):
            save.apply(&o, ghost: ghost); store(); withAnimation(.spring(duration: 0.5, bounce: 0.4)) { banner = "Finish"; popups = [] }
            after(1.7) { [self] in guard screen == .race else { return }; withAnimation(.spring(duration: 0.7, bounce: 0.2)) { banner = nil; outcome = o; screen = .results } }
        case .paused: setPaused(true)
        }
    }

    // MARK: Keyboard

    /// Returns true when the key was used.
    func key(_ k: Key, down: Bool) -> Bool {
        if screen == .race && !paused && outcome == nil {
            if k == .back { if down { setPaused(true) }; return true }
            if k == .restart { if down { restart() }; return true }
            down ? game.press(k) : game.release(k); return true
        }
        guard down, !curtain else { return true }
        let yes = k == .confirm || k == .boost
        if settings { if k == .back || yes { setSettings(false) }; return true }
        if paused { switch k { case .up: pauseIndex = (pauseIndex + 3) % 4; sound?.play(.move); case .down: pauseIndex = (pauseIndex + 1) % 4; sound?.play(.move); case .back: setPaused(false); case .restart: restart(); default: if yes { pauseAction(pauseIndex) } }; return true }
        switch screen {
        case .home: if k == .up { homeIndex = (homeIndex + 2) % 3; sound?.play(.move) } else if k == .down { homeIndex = (homeIndex + 1) % 3; sound?.play(.move) } else if yes { homeAction(homeIndex) }
        case .worlds: switch k { case .left: selectWorld(worldIndex - 1); case .right: selectWorld(worldIndex + 1); case .up: selectEvent(eventIndex - 1); case .down: selectEvent(eventIndex + 1); case .back: go(.home); default: if yes { startEvent() } }
        case .garage: switch k { case .left: pick(picks[tab.rawValue] - 1); case .right: pick(picks[tab.rawValue] + 1); case .up: setTab(GarageTab(rawValue: (tab.rawValue + 3) % 4)!); case .down: setTab(GarageTab(rawValue: (tab.rawValue + 1) % 4)!); case .back: go(.home); default: if yes { confirmPick() } }
        case .results: if yes { playNext() } else if k == .restart { startEvent() } else if k == .back { leaveRace() }
        case .race: break
        }
        return true
    }
    func homeAction(_ i: Int) { homeIndex = i; i == 0 ? go(.worlds) : i == 1 ? go(.garage) : setSettings(true) }
    func pauseAction(_ i: Int) { switch i { case 0: setPaused(false); case 1: restart(); case 2: setSettings(true); default: sound?.play(.click); leaveRace() } }
}
