#if os(macOS)
import AppKit
import SceneKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!, model: AppModel!, tour: String?, menus: MenuBar!, pad: Pad!, discord: Discord?
    private var down: Set<UInt16> = []   // keys the player is physically holding
    func applicationDidFinishLaunching(_ n: Notification) {
        let save = tour == nil ? Save.load() : DevTools.tourSave()
        model = AppModel(save: save, sound: tour == nil ? Sound(music: save.music, effects: save.effects, muted: save.muted ?? false) : nil, persist: tour == nil)
        let frame = NSRect(x: 0, y: 0, width: 1360, height: 850), box = NSView(frame: frame)
        let v = SCNView(frame: frame, options: nil); v.scene = model.game.scene; v.pointOfView = model.game.rig.camera; v.delegate = model.game; v.autoresizingMask = [.width, .height]
        v.antialiasingMode = .multisampling4X; v.preferredFramesPerSecond = 120 /* as fast as the display goes; a 60 Hz screen gets 60 */; v.rendersContinuously = true; v.isPlaying = true; v.backgroundColor = .black; model.view = v; Post.attach(v); box.addSubview(v)
        let h = NSHostingView(rootView: RootView().environment(model)); h.frame = frame; h.autoresizingMask = [.width, .height]; h.sizingOptions = []; box.addSubview(h)
        window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Kitty Kart"; window.titleVisibility = .hidden; window.titlebarAppearsTransparent = true; window.contentView = box; window.contentMinSize = NSSize(width: 1100, height: 760); window.collectionBehavior = .fullScreenPrimary
        window.appearance = NSAppearance(named: .darkAqua); window.delegate = self; window.isReleasedWhenClosed = false; window.center(); if tour == nil, let f = WindowMemory.fit(WindowMemory.saved, NSScreen.screens.map(\.visibleFrame), least: window.contentMinSize) { window.setFrame(f, display: false) }; if CommandLine.arguments.contains("--sizes") { window.orderBack(nil) } else { window.makeKeyAndOrderFront(nil); NSApp.activate() }
        window.acceptsMouseMovedEvents = true; NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] e in if let self, e.window === self.window { self.model.pointerMoved(e.locationInWindow) }; return e }
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] e in self?.key(e) == true ? nil : e }
        menus = MenuBar(self); NSApp.mainMenu = menus.bar
        pad = Pad(model, live: tour == nil); if tour == nil { discord = Discord(model) }; model.stillHeld = { [weak self] in Set((self?.down ?? []).compactMap { AppDelegate.driving[$0] }).union(self?.pad.stillHeld ?? []) }
        func motion() { model.calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }; motion(); NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { _ in motion() }
        // While a menu is open, or another window is in front, key releases go elsewhere. Afterwards, ask the keyboard itself.
        NotificationCenter.default.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in self?.recheckKeys() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { withAnimation(.easeOut(duration: 0.8)) { self.model.curtain = false } }
        if let tour { switch CommandLine.arguments[1] { case "--keys": DevTools.keys(self, tour); case "--sizes": DevTools.sizes(self, tour); case "--audit": DevTools.audit(self, tour); case "--tank": DevTools.tank(self, tour); default: DevTools.tour(self, tour) } }
    }
    static let keys: [UInt16: Key] = [126: .up, 13: .up, 125: .down, 1: .down, 123: .left, 0: .left, 124: .right, 2: .right, 49: .boost, 36: .confirm, 76: .confirm, 53: .back, 15: .restart, 46: .mute, 12: .prev, 14: .next, 8: .look]
    /// The keys a race can pick up again after a pause. Shift counts as a key here.
    static let driving: [UInt16: Key] = { var d = keys.filter { [.up, .down, .left, .right, .boost, .look].contains($0.value) }; d[56] = .drift; d[60] = .drift; return d }()
    private func recheckKeys() {
        for c in down where !CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(c)) { down.remove(c); model.pressed.remove(c); if let k = AppDelegate.driving[c] { model.game.release(k) } }
    }
    private func track(_ e: NSEvent) {
        let c = e.keyCode
        if e.type == .flagsChanged { let f: [UInt16: NSEvent.ModifierFlags] = [56: .shift, 60: .shift, 54: .command, 55: .command, 59: .control, 62: .control, 58: .option, 61: .option, 63: .function]; guard let m = f[c] else { return }; if e.modifierFlags.contains(m) { down.insert(c) } else { down = down.filter { f[$0] != m } } }
        else if e.type == .keyDown { down.insert(c); if e.modifierFlags.contains(.command) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.down.remove(c); self?.model.pressed.remove(c) } } } // macOS never reports letting go of these
        else { down.remove(c) }
        if model.controls { model.pressed = down } else if !model.pressed.isEmpty { model.pressed = [] }
    }
    private func key(_ e: NSEvent) -> Bool {
        guard window.isKeyWindow, !model.typing else { return false }; track(e) // while a drawing's name is typed, every key is the text box's
        if e.type == .keyDown, model.padActive { model.padActive = false }
        if e.type == .flagsChanged { if e.keyCode == 56 || e.keyCode == 60 { _ = model.key(.drift, down: e.modifierFlags.contains(.shift)) }; return false }
        if e.modifierFlags.contains(.command) || e.modifierFlags.contains(.control) { return false }
        // Globe+F, the standard Mac shortcut. Handled and swallowed here, so the menu can't toggle it a second time.
        if e.type == .keyDown, e.keyCode == 3, e.modifierFlags.intersection([.function, .shift, .option]) == .function { if !e.isARepeat { window.toggleFullScreen(nil) }; return true }
        if model.sandbox, e.type == .keyDown, !e.isARepeat, let i = [18, 19, 20, 21].firstIndex(of: e.keyCode) { model.sandboxRun { $0.open(Gift.allCases[i], $0.player) }; return true }
        guard let k = AppDelegate.keys[e.keyCode] else { return e.type == .keyDown }
        if e.type == .keyDown, e.isARepeat { model.keyRepeat(k); return true }
        return model.key(k, down: e.type == .keyDown)
    }
    func windowWillEnterFullScreen(_ n: Notification) { withAnimation(.easeInOut(duration: 0.4)) { model.fullScreen = true } }
    func windowWillExitFullScreen(_ n: Notification) { withAnimation(.easeInOut(duration: 0.4)) { model.fullScreen = false } }
    func windowDidResignKey(_ n: Notification) { if tour == nil { model.setPaused(true) } }
    func windowDidBecomeKey(_ n: Notification) { if tour == nil { recheckKeys() } }
    private func rememberWindow() { if tour == nil, window != nil, !model.fullScreen, !window.styleMask.contains(.fullScreen), window.isVisible { WindowMemory.store(window.frame) } }
    func windowDidMove(_ n: Notification) { rememberWindow() }
    func windowDidResize(_ n: Notification) { rememberWindow() }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
}

let app = NSApplication.shared, args = CommandLine.arguments
if args.count > 2, ["--assets", "--selftest"].contains(args[1]) { args[1] == "--assets" ? DevTools.assets(args[2]) : DevTools.selftest(args[2]); exit(0) }
if args.count > 1, args[1] == "--uitest" { var bad = 0; DevTools.interface { print($0 ? "PASS" : "FAIL", $1); if !$0 { bad += 1 } }; print(bad == 0 ? "ALL PASS" : "\(bad) FAILED"); exit(bad == 0 ? 0 : 1) }
if args.count > 2, args[1] == "--discord" { MainActor.assumeIsolated { DevTools.discordArt(args[2]) }; exit(0) }
if args.count > 1, args[1] == "--discordtest" { var bad = 0; DevTools.discord { print($0 ? "PASS" : "FAIL", $1); if !$0 { bad += 1 } }; print(bad == 0 ? "ALL PASS" : "\(bad) FAILED"); exit(bad == 0 ? 0 : 1) }
if args.count > 2, args[1] == "--karts" { DevTools.karts(args[2]); exit(0) }
if args.count > 2, args[1] == "--dmg" { DevTools.dmg(args[2]); exit(0) }
if args.count > 2, args[1] == "--sounds" { DevTools.sounds(args[2]); exit(0) }
if args.count > 2, args[1] == "--icon" { DevTools.icon(args[2]); exit(0) }
if args.count > 2, args[1] == "--moments" { DevTools.moments(args[2]); exit(0) }
if args.count > 2, args[1] == "--cast" { DevTools.cast(args[2]); exit(0) }
if args.count > 1, args[1] == "--tracks" { DevTools.tracks(0); exit(0) }
if args.count > 2, args[1] == "--looks" { DevTools.looks(args[2], only: args.count > 3 ? Int(args[3]) : nil); exit(0) }
if args.count > 2, args[1] == "--readme" { MainActor.assumeIsolated { DevTools.readme(args[2], pick: args.count > 3 ? Int(args[3]) : nil) }; exit(0) }
if args.count > 2, args[1] == "--scenes" { DevTools.scenes(args[2], only: args.count > 3 ? Int(args[3]) : nil, made: args.count > 4 ? try? Fit.theme(DevTools.shape(args[4]), world: Int(args[3]) ?? 0).get() : nil); exit(0) } // `--scenes dir world bean`: a drawn track there
if args.count > 1, args[1] == "--drift" { DevTools.drift(args.count > 2 ? Int(args[2]) ?? 3 : 3); exit(0) }
if args.count > 1, args[1] == "--trials" { DevTools.trials(args.count > 2 ? Int(args[2]) ?? 3 : 3); exit(0) }
if args.count > 1, args[1] == "--balance" { DevTools.balance(args.count > 2 ? Int(args[2]) ?? 5 : 5); exit(0) }
Measure.on = args.count > 1 && args[1] == "--audit" // before any view is made
let delegate = AppDelegate(); if args.count > 2, ["--tour", "--keys", "--sizes", "--audit", "--tank"].contains(args[1]) { delegate.tour = args[2] }
app.delegate = delegate; app.setActivationPolicy(.regular)
app.run()
#else
import UIKit
// iPhone and iPad: the app delegate and the game screen are in Sources/iOS.
let args = CommandLine.arguments
if args.count > 1, args[1] == "--selftest" { exit(PhoneTests.run()) }
if args.count > 1, args[1] == "--bench" { PhoneBench.run(width: args.count > 3 ? Int(args[2]) ?? 2622 : 2622, height: args.count > 3 ? Int(args[3]) ?? 1206 : 1206); exit(0) } // `--bench width height`, in pixels; an iPhone 17's screen by default
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(PhoneAppDelegate.self))
#endif
