#if os(macOS)
import AppKit

/// The menu bar. Plain Esc and M are shown here but handled by the game first, so they can never act twice.
final class MenuBar: NSObject, NSMenuItemValidation {
    let bar = NSMenu(); private unowned let owner: AppDelegate
    private(set) var items: [NSMenuItem] = []
    init(_ d: AppDelegate) {
        owner = d; super.init()
        func menu(_ title: String, _ f: (NSMenu) -> Void) -> NSMenu { let m = NSMenu(title: title), i = NSMenuItem(title: title, action: nil, keyEquivalent: ""); f(m); i.submenu = m; bar.addItem(i); return m }
        @discardableResult func add(_ m: NSMenu, _ t: String, _ a: Selector, _ k: String = "", _ mods: NSEvent.ModifierFlags = .command, mine: Bool = false) -> NSMenuItem { let i = m.addItem(withTitle: t, action: a, keyEquivalent: k); i.keyEquivalentModifierMask = mods; if mine { i.target = self }; items.append(i); return i }
        _ = menu("Kitty Kart") { m in
            add(m, "About Kitty Kart", #selector(NSApplication.orderFrontStandardAboutPanel(_:))); m.addItem(.separator()); add(m, "Settings…", #selector(settings), ",", mine: true); m.addItem(.separator())
            add(m, "Hide Kitty Kart", #selector(NSApplication.hide(_:)), "h"); add(m, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]); add(m, "Show All", #selector(NSApplication.unhideAllApplications(_:))); m.addItem(.separator()); add(m, "Quit Kitty Kart", #selector(NSApplication.terminate(_:)), "q") }
        _ = menu("Game") { m in add(m, "Pause", #selector(pause), "\u{1B}", [], mine: true); add(m, "Restart", #selector(restart), "r", mine: true); m.addItem(.separator()); add(m, "Mute", #selector(mute), "m", [], mine: true) }
        let w = menu("Window") { m in add(m, "Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"); add(m, "Zoom", #selector(NSWindow.performZoom(_:))); add(m, "Close", #selector(NSWindow.performClose(_:)), "w"); m.addItem(.separator()); add(m, "Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]) }
        let h = menu("Help") { m in add(m, "Kitty Kart Controls", #selector(controls), "?", mine: true); add(m, "Driving Lesson", #selector(lesson), mine: true) }
        NSApp.windowsMenu = w; NSApp.helpMenu = h
    }
    private var model: AppModel { owner.model }
    @objc func settings() { owner.window.makeKeyAndOrderFront(nil); model.openSettings() }
    @objc func pause() { model.setPaused(!model.paused) }
    @objc func restart() { model.screen == .results ? model.startEvent() : model.restart() }
    @objc func mute() { model.setMuted(!model.muted) }
    @objc func controls() { owner.window.makeKeyAndOrderFront(nil); model.openControls() }
    @objc func lesson() { owner.window.makeKeyAndOrderFront(nil); model.startLesson() }
    func validateMenuItem(_ i: NSMenuItem) -> Bool {
        guard let m = owner.model, !m.curtain else { return false }; let racing = m.screen == .race && m.outcome == nil
        switch i.action {
        case #selector(pause): i.title = m.paused ? "Resume" : "Pause"; return racing && !m.settings && !m.controls && owner.window.isKeyWindow
        case #selector(restart): return (racing || m.screen == .results) && !m.settings && !m.controls
        case #selector(lesson): return !m.inRace
        case #selector(mute): i.title = m.muted ? "Unmute" : "Mute"; return true
        case #selector(settings): return !m.settings && m.screen != .results
        case #selector(controls): return !m.controls && m.screen != .results
        default: return true }
    }
}

/// Where the window was last time. Full screen and the test modes never change it.
enum WindowMemory {
    static let key = "window"
    static func store(_ f: NSRect) { UserDefaults.standard.set(NSStringFromRect(f), forKey: key) }
    static var saved: NSRect? { (UserDefaults.standard.string(forKey: key) ?? UserDefaults(suiteName: "local.kittycart.game")?.string(forKey: key)).map(NSRectFromString).flatMap { $0.width > 0 ? $0 : nil } }
    /// The saved frame, pulled fully onto a screen that still exists. Nil means centre it as usual.
    static func fit(_ f: NSRect?, _ screens: [NSRect], least: NSSize) -> NSRect? {
        guard var f, !screens.isEmpty else { return nil }
        func shared(_ s: NSRect) -> CGFloat { let i = s.intersection(f); return i.isNull ? 0 : i.width*i.height }
        let s = screens.max { shared($0) < shared($1) }!, home = shared(s) > 0 ? s : screens[0]
        f.size.width = min(max(f.width, least.width), max(home.width, least.width)); f.size.height = min(max(f.height, least.height), max(home.height, least.height))
        if shared(s) == 0 { f.origin = NSPoint(x: home.midX - f.width/2, y: home.midY - f.height/2) }
        f.origin.x = min(max(f.minX, home.minX), max(home.minX, home.maxX - f.width)); f.origin.y = min(max(f.minY, home.minY), max(home.minY, home.maxY - f.height)); return f
    }
}
#endif
