import Foundation

/// What friends see on your Discord profile while you play. Off unless the player turns it on in Settings.
/// It holds only what's on screen: no names typed by the player, no progress beyond stars, nothing about the Mac.
struct Presence: Equatable {
    var details: String, state: String?
    var large = "logo", largeText: String      // the game's logo; pointing at it names the world
    var small: String?, smallText: String?    // the event's badge
    var since: Date?, until: Date?            // Discord counts up from one, or down to the other

    /// Clocks are worked out afresh each second, so ones a moment apart are the same clock.
    static func == (a: Presence, b: Presence) -> Bool { a.headline == b.headline && a.state == b.state && near(a.since, b.since) && near(a.until, b.until) }
    private static func near(_ a: Date?, _ b: Date?) -> Bool { if let a, let b { return abs(a.timeIntervalSince(b)) < 2 }; return a == nil && b == nil }
    /// A new headline is worth sending at once; a new place or lap can wait a little.
    var headline: [String?] { [details, large, largeText, small, smallText] }

    static func ordinal(_ n: Int) -> String { "\(n)\((11...13).contains(n % 100) ? "th" : [1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th")" }
    static let badges = ["race", "rush", "trial", "free"]

    init(_ m: AppModel, opened: Date, now: Date = Date()) {
        let world = m.inRace ? m.racing.world : m.worldIndex
        largeText = Theme.all[world].name; details = ""
        guard m.inRace else {
            since = opened
            switch m.screen {
            case .garage: details = "In the garage"; state = ["Choosing a racer", "Choosing a kart", "Choosing a paint", "Choosing a trail"][m.tab.rawValue]
            case .worlds: details = "Choosing an event"; state = Theme.all[world].name
            case .free: details = m.drawing ? "Drawing a track" : "Setting up a free race"; state = m.drawing ? nil : Theme.all[world].name
            default: details = "In the menus"; if !m.sandbox { state = "\(m.save.totalStars) of \(Theme.all.count*EventKind.events.count*3) stars" }
            }
            if m.sandbox { details += " (Sandbox)" }
            return
        }
        let e = m.racing, h = m.hud
        details = "\(e.kind.title) in \(largeText)" + (m.sandbox ? " (Sandbox)" : "")
        small = Presence.badges[e.kind.rawValue]; smallText = "Driving the \(Chassis.all[m.save.kart ?? 0].name)"
        if e.kind == .free, let f = e.free { smallText = "\(f.draw ? "A hand-drawn track" : "Original track"), \(f.rivals.title.lowercased())\(f.rivals == .off ? "" : " rivals")" }
        if m.screen == .results, let o = m.outcome {
            var s: [String] = []
            if e.kind == .rush { s.append("\(o.tally.coins) coins") } else { if let p = o.place, h.field > 1 { s.append(p == 0 ? "Won" : "Finished \(Presence.ordinal(p + 1))") }; if let t = o.time { s.append(timeText(t)) } }
            if o.stars > 0 { s.append("\(o.stars) \(o.stars == 1 ? "star" : "stars")") }
            state = s.isEmpty ? "Finished" : s.joined(separator: ", "); return
        }
        if m.paused { state = "Paused"; return }
        if m.lesson != nil { state = "Learning to drive"; return }
        guard h.time > 0 else { state = "On the starting line"; return }
        let lap = "Lap \(min(h.lap, h.laps)) of \(h.laps)"
        if e.kind == .rush { state = "\(h.coins) coins"; until = h.timeLeft.map { now.addingTimeInterval(Double($0)) }; return }
        state = h.field > 1 ? "\(Presence.ordinal(h.place + 1)) of \(h.field), \(lap.lowercased())" : lap
        since = now.addingTimeInterval(-Double(h.time))
    }

    /// Discord's own names for all this. Its limit is 128 characters a line.
    var activity: [String: Any] {
        var a: [String: Any] = ["type": 0, "details": String(details.prefix(128)), "instance": false], pics = ["large_image": large, "large_text": largeText], t: [String: Int] = [:]
        if let state, state.count > 1 { a["state"] = String(state.prefix(128)) }
        if let small { pics["small_image"] = small }; if let smallText { pics["small_text"] = smallText }
        if let since { t["start"] = Int(since.timeIntervalSince1970) }; if let until { t["end"] = Int(until.timeIntervalSince1970) }
        a["assets"] = pics; if !t.isEmpty { a["timestamps"] = t }
        return a
    }
}

enum DiscordState { case off, looking, on, refused
    var note: String { switch self { case .off: "Friends see your race on your profile"; case .looking: "Waiting for Discord to open"; case .on: "Showing on your profile"; case .refused: "Discord didn't accept the game" } } }

#if os(macOS)
/// The socket to the Discord app on this Mac. Each message is two little-endian numbers, its kind and its length, then JSON.
/// Every call may wait a moment for an answer, so they're only made from Discord's own queue.
final class DiscordSocket {
    enum Failure: Error { case closed, refused }
    private var fd: Int32 = -1
    deinit { close() }
    func close() { if fd >= 0 { Darwin.close(fd); fd = -1 } }

    /// Finds Discord (or its Canary and PTB versions) and introduces the game.
    static func open(id: String, folders: [String]) throws -> DiscordSocket {
        for f in folders { for n in 0..<10 {
            let s = DiscordSocket(); guard s.connect((f as NSString).appendingPathComponent("discord-ipc-\(n)")) else { continue }
            try s.write(0, ["v": 1, "client_id": id]); let r = try s.read(); guard r["evt"] as? String == "READY" else { throw Failure.refused }
            return s
        } }
        throw Failure.closed
    }
    private func connect(_ path: String) -> Bool {
        var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX); let bytes = Array(path.utf8); guard bytes.count < MemoryLayout.size(ofValue: a.sun_path) else { return false }
        withUnsafeMutableBytes(of: &a.sun_path) { $0.copyBytes(from: bytes) }
        fd = socket(AF_UNIX, SOCK_STREAM, 0); guard fd >= 0 else { return false }
        var one: Int32 = 1, wait = timeval(tv_sec: 3, tv_usec: 0), size = socklen_t(MemoryLayout<timeval>.size) // a closed Discord mustn't end the game, and a stuck one mustn't hold it
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, 4); setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, size); setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &wait, size); size = socklen_t(MemoryLayout<sockaddr_un>.size)
        if withUnsafePointer(to: &a, { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, size) } }) == 0 { return true }
        close(); return false
    }
    static func frame(_ kind: UInt32, _ body: Data) -> Data { var d = Data(); for v in [kind, UInt32(body.count)] { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }; return d + body }
    private func write(_ kind: UInt32, _ json: [String: Any]) throws { try send(DiscordSocket.frame(kind, JSONSerialization.data(withJSONObject: json))) }
    private func send(_ d: Data) throws { var at = 0; while at < d.count { let n = d.withUnsafeBytes { Darwin.send(fd, $0.baseAddress! + at, d.count - at, 0) }; guard n > 0 else { throw Failure.closed }; at += n } }
    private func take(_ n: Int) throws -> Data { var d = Data(count: n), at = 0; while at < n { let k = d.withUnsafeMutableBytes { recv(fd, $0.baseAddress! + at, n - at, 0) }; guard k > 0 else { throw Failure.closed }; at += k }; return d }
    /// The next real message, answering any pings on the way.
    private func read() throws -> [String: Any] {
        while true {
            let h = [UInt8](try take(8)); func number(_ i: Int) -> Int { (0..<4).reduce(0) { $0 | Int(h[i + $1]) << (8*$1) } }
            let kind = number(0), n = number(4); guard n <= 1 << 20 else { throw Failure.closed }; let body = try take(n)
            switch kind { case 1: return (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
            case 2: let code = ((try? JSONSerialization.jsonObject(with: body)) as? [String: Any])?["code"] as? Int; throw code == 4000 ? Failure.refused : Failure.closed // 4000: it doesn't know the application
            case 3: try send(DiscordSocket.frame(4, body)); default: break }
        }
    }
    /// Shows this on the profile, or clears it, and returns Discord's answer.
    @discardableResult func show(_ activity: [String: Any]?) throws -> [String: Any] {
        let nonce = UUID().uuidString
        try write(1, ["cmd": "SET_ACTIVITY", "nonce": nonce, "args": ["pid": Int(getpid()), "activity": activity ?? NSNull()] as [String: Any]])
        while true { let r = try read(); if r["nonce"] as? String == nonce { return r } }
    }
    /// Reads anything that has arrived by itself, and notices if Discord has quit.
    func check() throws { var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0); while poll(&p, 1, 0) > 0 { _ = try read() } }
}

/// Keeps the profile in step with the game: once a second it looks at what's on screen, and only tells Discord when that has changed.
/// Discord allows five updates in 20 seconds. This sends far fewer: a new screen or race after 5 seconds at the soonest, a new place or lap after 15.
final class Discord {
    /// From discord.com/developers/applications. It's public, not a secret. Without one, Settings leaves the switch out.
    static let appID = "1586441626396663871"
    static var id: String { ProcessInfo.processInfo.environment["KITTYKART_DISCORD_ID"] ?? appID }
    static var folders: [String] { let e = ProcessInfo.processInfo.environment; return ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"].compactMap { e[$0] } + [NSTemporaryDirectory(), "/tmp"] }

    private weak var model: AppModel?, timer: Timer?
    private let id: String, folders: [String], pace: (new: Double, small: Double, retry: Double), opened = Date(), queue = DispatchQueue(label: "discord", qos: .utility)
    private var socket: DiscordSocket?, sent: Presence?, sentAt = Date.distantPast, triedAt = Date.distantPast, busy = false, refused = false
    init(_ m: AppModel, id: String = Discord.id, folders: [String] = Discord.folders, pace: (new: Double, small: Double, retry: Double) = (5, 15, 10), every: Double = 1) {
        model = m; self.id = id; self.folders = folders; self.pace = pace; m.discordReady = !id.isEmpty; guard !id.isEmpty else { return }
        let t = Timer(timeInterval: every, repeats: true) { [weak self] _ in self?.tick() }; t.tolerance = every/4; RunLoop.main.add(t, forMode: .common); timer = t
    }
    deinit { timer?.invalidate() }
    private func say(_ s: DiscordState) { if let model, model.discord != s { model.discord = s } }
    /// Does the waiting away from the game, then comes back to the main thread. A failure drops the socket, and it's looked for again later.
    private func work(_ f: @escaping () throws -> DiscordSocket?, _ done: @escaping () -> Void = {}) {
        busy = true
        queue.async { let r = Result { try f() }; DispatchQueue.main.async { [weak self] in guard let self else { return }; self.busy = false
            switch r { case .success(let s): self.socket = s; done()
            case .failure(let e): self.socket = nil; self.sent = nil; if case DiscordSocket.Failure.refused = e { self.refused = true; NSLog("Discord didn't accept application ID \(self.id)") } }
            self.say(self.model?.discordOn != true ? .off : self.refused ? .refused : self.socket == nil ? .looking : .on) } }
    }
    private func tick() {
        guard let model, !busy else { return }; let now = Date()
        guard model.discordOn else { refused = false; triedAt = .distantPast; sent = nil; say(.off); if let s = socket { work { try? s.show(nil); s.close(); return nil } }; return }
        guard !refused else { return }
        guard let s = socket else { guard now.timeIntervalSince(triedAt) >= pace.retry else { return }; triedAt = now; let id = id, folders = folders; work { try DiscordSocket.open(id: id, folders: folders) }; return }
        guard !model.curtain else { return } // between screens
        let p = Presence(model, opened: opened, now: now), gap = now.timeIntervalSince(sentAt)
        if p != sent, sent == nil || gap >= (p.headline == sent?.headline ? pace.small : pace.new) { sentAt = now; triedAt = now; work({ let r = try s.show(p.activity); if r["evt"] as? String == "ERROR" { NSLog("Discord: \(r["data"] ?? "")") }; return s }) { [weak self] in self?.sent = p } }
        else if now.timeIntervalSince(triedAt) >= pace.retry { triedAt = now; work { try s.check(); return s } }
    }
}
#endif
