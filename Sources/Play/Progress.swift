import Foundation

enum EventKind: Int, CaseIterable, Codable { case race, rush, trial, free
    var title: String { ["Grand Prix", "Coin Rush", "Time Trial", "Free race"][rawValue] }
    var symbol: String { ["flag.checkered", "centsign.circle.fill", "stopwatch.fill", "flag.2.crossed.fill"][rawValue] }
    /// The three events of each world, which earn stars. A free race earns nothing.
    static let events: [EventKind] = [.race, .rush, .trial]
}
/// A free race, set up by the player: no stars, prizes or missions, only lap times.
struct FreeRace: Equatable, Codable {
    enum Rivals: Int, CaseIterable, Codable { case off, gentle, normal, fast, expert
        var title: String { ["No rivals", "Gentle", "Normal", "Fast", "Expert"][rawValue] }
        /// How good the rivals are, the same in every world: the worlds' own rivals get better as the main game goes on, but here you choose.
        var skill: Float { [0, 0.93, 1, 1.06, 1.12][rawValue] }
    }
    /// A little more or less in each world, for how hard its own track is to drive.
    static let trackSkill: [Float] = [0.01, -0.015, 0.015, 0.025, -0.035]
    var laps = 3, rivals = Rivals.normal
    var draw = false        // the world's original track, or one the player drew
    var drawn: UUID? = nil  // which drawing
    static let lapRange = 1...9
}
struct EventSpec: Equatable {
    let world: Int, kind: EventKind
    var free: FreeRace? = nil
    var id: String { kind == .free ? "free" : "\(world)-\(kind.rawValue)" }
    var laps: Int { kind == .free ? free?.laps ?? 3 : kind == .race ? 3 : kind == .trial ? 2 : 99 }
    static let rushSeconds: Float = 60
    /// Two-lap times for one, two and three stars.
    static let trialTimes: [[Float]] = [[58,50,45],[57,49,44],[63,54,48],[75,65,58],[84,73,65]]
    static let rushGoals: [[Int]] = [[50,85,120],[50,85,115],[50,85,115],[40,65,90],[35,55,75]]
    var goals: [String] {
        switch kind {
        case .race: ["Finish 3rd", "Finish 2nd", "Win"]
        case .rush: EventSpec.rushGoals[world].map { "\($0) coins" }
        case .trial: EventSpec.trialTimes[world].map { "Under \(timeText($0, short: true))" }
        case .free: []
        }
    }
    var summary: String {
        switch kind { case .race: "3 laps, 6 racers"; case .rush: "Collect coins for 60 seconds"; case .trial: "2 laps against your own ghost"; case .free: "Just for fun" }
    }
}
func timeText(_ t: Float, short: Bool = false) -> String { short ? String(format: "%d:%02d", Int(t)/60, Int(t) % 60) : String(format: "%d:%05.2f", Int(t)/60, t.truncatingRemainder(dividingBy: 60)) }

struct Mission: Codable, Identifiable, Equatable {
    enum Goal: Int, Codable, CaseIterable { case coins, drift, tricks, podiums, boost, draft, gifts, launches }
    var id: UUID
    var goal: Goal
    var target: Float
    var progress: Float
    var reward: Int
    init(goal: Goal, target: Float, reward: Int) { id = UUID(); self.goal = goal; self.target = target; progress = 0; self.reward = reward }
    var done: Bool { progress >= target }
    var title: String {
        let n = Int(target)
        switch goal {
        case .coins: return "Collect \(n) coins"; case .drift: return "Drift for \(n) seconds"; case .tricks: return "Land \(n) tricks"; case .podiums: return n == 1 ? "Finish on a podium" : "Finish on \(n) podiums"
        case .boost: return "Boost for \(n) seconds"; case .draft: return "Slipstream for \(n) seconds"; case .gifts: return "Open \(n) gifts"; case .launches: return n == 1 ? "Get a rocket start" : "Get \(n) rocket starts"
        }
    }
    var symbol: String { ["centsign.circle.fill","arrow.trianglehead.turn.up.right.circle.fill","sparkles","trophy.fill","flame.fill","wind","gift.fill","bolt.fill"][goal.rawValue] }
    static func make(_ g: Goal, tier: Int) -> Mission {
        let k = 1 + Float(min(tier, 12))*0.22, base: Float = [60,15,4,1,12,6,5,1][g.rawValue]
        return Mission(goal: g, target: (base*k).rounded(), reward: 80 + min(tier, 12)*20)
    }
}

/// What a finished event did for you.
struct Tally { var coins = 0; var drift: Float = 0, boost: Float = 0, draft: Float = 0; var tricks = 0, gifts = 0, launches = 0 }
struct Outcome {
    var spec: EventSpec, place: Int?, time: Float?, tally: Tally, rows: [(racer: Int, time: Float?)]
    var laps: [Float] = []   // each lap's time, for a free race
    var stars = 0, newStars = 0, prize = 0, starBonus = 0, isBest = false, missions: [Mission] = [], unlocked: String?
    var total: Int { tally.coins + prize + starBonus + missions.reduce(0) { $0 + $1.reward } }
}

struct Save: Codable {
    var coins = 0, stars: [String: Int] = [:], bestTime: [String: Float] = [:], bestCoins: [String: Int] = [:], ghosts: [String: [Float]] = [:]
    var racers: Set<Int> = [0, 1], paints: Set<Int> = [0, 1], trails: Set<Int> = [0], racer = 0, paint = 0, trail = 0
    var missions: [Mission] = [], missionTier = 0, world = 0   // older saves also hold `upgrades`, which is no longer read
    var music = 0.7, effects = 0.9
    var muted: Bool? // optional, like any setting added later: a missing required one would make older saves unreadable
    var look: Int?   // which Look; nil is the first, Soft Plush
    var drawn: [DrawnTrack]?   // tracks the player drew, for Free race; nil in saves from before drawing
    var assist: Bool?          // steering assist; nil is on for touch screens, off elsewhere
    var padTriggers: Bool?     // a controller drives with its triggers, as realistic racers do; nil is A, as kart games do
    var discord: Bool?         // show the race on the player's Discord profile; nil is off, so nobody shares without choosing to
    var touch: TouchPrefs?     // the touch controls' own options, on iPhone and iPad

    var kart: Int?, karts: Set<Int>?, taught: Bool?   // `taught`: the first race's lesson is over
    var kartsOwned: Set<Int> { karts ?? [0] }

    var everythingOpen: Bool? // only ever set on Sandbox's temporary copy

    static let prizes = [120, 80, 60, 40, 30, 20]
    var totalStars: Int { stars.values.reduce(0, +) }
    func stars(_ e: EventSpec) -> Int { stars[e.id] ?? 0 }
    func worldOpen(_ w: Int) -> Bool { everythingOpen == true || totalStars >= Theme.all[w].stars }
    /// Each event opens once you have a star in the one before it.
    func open(_ e: EventSpec) -> Bool { worldOpen(e.world) && (e.kind == .race || everythingOpen == true || stars(EventSpec(world: e.world, kind: EventKind(rawValue: e.kind.rawValue - 1)!)) > 0) }

    /// Where to point the player: the first open event without a star, or failing that the first with stars left to earn.
    func nextEvent(in w: Int) -> Int {
        let open = EventKind.events.map { EventSpec(world: w, kind: $0) }.filter(open)
        return (open.first { stars($0) == 0 } ?? open.first { stars($0) < 3 })?.kind.rawValue ?? 0
    }
    mutating func openEverything() { everythingOpen = true; racers = Set(Racer.all.map(\.id)); paints = Set(Paint.all.map(\.id)); trails = Set(Trail.all.map(\.id)); karts = Set(Chassis.all.map(\.id)) }
    mutating func fillMissions() {
        while missions.count < 3 {
            let used = Set(missions.map(\.goal)), free = Mission.Goal.allCases.filter { !used.contains($0) }
            missions.append(.make(missionTier < 3 ? [.coins, .drift, .tricks].first { free.contains($0) } ?? free[0] : free.randomElement()!, tier: missionTier)); missionTier += 1
        }
    }
    static func rate(_ o: Outcome) -> Int {
        switch o.spec.kind {
        case .race: return max(0, 3 - (o.place ?? 9))
        case .rush: return EventSpec.rushGoals[o.spec.world].filter { o.tally.coins >= $0 }.count
        case .trial: return EventSpec.trialTimes[o.spec.world].filter { (o.time ?? .infinity) <= $0 }.count
        case .free: return 0
        }
    }
    /// Banks coins, stars, records and mission progress. `place` counts from zero.
    mutating func apply(_ o: inout Outcome, ghost: [Float]) {
        guard o.spec.kind != .free else { return } // free races leave progress, coins and missions alone
        let e = o.spec, openBefore = Theme.all.indices.filter(worldOpen)
        o.stars = Save.rate(o); o.newStars = max(0, o.stars - stars(e)); if o.newStars > 0 { stars[e.id] = o.stars }
        o.starBonus = o.newStars*60; o.prize = e.kind == .race ? Save.prizes[min(o.place ?? 5, 5)] : 20 + o.stars*25
        if e.kind != .rush, let t = o.time, t < bestTime[e.id] ?? .infinity { bestTime[e.id] = t; o.isBest = true; if e.kind == .trial { ghosts[e.id] = ghost } }
        if e.kind == .rush, o.tally.coins > bestCoins[e.id] ?? 0 { bestCoins[e.id] = o.tally.coins; o.isBest = true }
        for i in missions.indices {
            let t = o.tally; missions[i].progress += [Float(t.coins), t.drift, Float(t.tricks), e.kind == .race && (o.place ?? 9) < 3 ? 1 : 0, t.boost, t.draft, Float(t.gifts), Float(t.launches)][missions[i].goal.rawValue]
        }
        o.missions = missions.filter(\.done); missions.removeAll(where: \.done); fillMissions(); coins += o.total
        if let w = Theme.all.indices.first(where: { worldOpen($0) && !openBefore.contains($0) }) { o.unlocked = Theme.all[w].name }
    }

    // MARK: Disk
    static var testFolder: URL?   // the self-test never touches real progress
    static var url: URL { testFolder.map { $0.appendingPathComponent("save.json") } ?? home }
    private static let home: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0], d = base.appendingPathComponent("KittyKart", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); let u = d.appendingPathComponent("save.json")
        carryOver(from: base.appendingPathComponent("KittyCart/save.json"), to: u); return u
    }()
    /// The game used to be called Kitty Cart and saved under that name. The first time, its save is copied across; the old one stays put, as a backup.
    @discardableResult static func carryOver(from old: URL, to new: URL) -> Bool {
        let fm = FileManager.default; guard !fm.fileExists(atPath: new.path), fm.fileExists(atPath: old.path) else { return false }
        return (try? fm.copyItem(at: old, to: new)) != nil
    }
    static func load() -> Save { var s = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Save.self, from: $0) } ?? Save(); s.fillMissions(); return s }
    func write() { guard everythingOpen != true else { return } // never Sandbox's copy
        do { try JSONEncoder().encode(self).write(to: Save.url, options: .atomic) } catch { NSLog("Could not save: \(error)") } }
}
