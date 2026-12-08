import AppKit
import SceneKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!, model: AppModel!, tour: String?
    func applicationDidFinishLaunching(_ n: Notification) {
        model = AppModel(save: tour == nil ? .load() : DevTools.tourSave(), sound: tour == nil ? Sound() : nil, persist: tour == nil)
        let frame = NSRect(x: 0, y: 0, width: 1360, height: 850), box = NSView(frame: frame)
        let v = SCNView(frame: frame, options: nil); v.scene = model.game.scene; v.pointOfView = model.game.rig.camera; v.delegate = model.game; v.autoresizingMask = [.width, .height]
        v.antialiasingMode = .multisampling4X; v.preferredFramesPerSecond = model.save.smooth ? 120 : 60; v.rendersContinuously = true; v.isPlaying = true; v.backgroundColor = .black; model.view = v; box.addSubview(v)
        let h = NSHostingView(rootView: RootView().environment(model)); h.frame = frame; h.autoresizingMask = [.width, .height]; h.sizingOptions = []; box.addSubview(h)
        window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Kitten Kart"; window.titleVisibility = .hidden; window.titlebarAppearsTransparent = true; window.contentView = box; window.contentMinSize = NSSize(width: 1100, height: 760); window.collectionBehavior = .fullScreenPrimary
        window.appearance = NSAppearance(named: .darkAqua); window.delegate = self; window.isReleasedWhenClosed = false; window.center(); if CommandLine.arguments.contains("--sizes") { window.orderBack(nil) } else { window.makeKeyAndOrderFront(nil); NSApp.activate() }
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] e in self?.key(e) == true ? nil : e }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { withAnimation(.easeOut(duration: 0.8)) { self.model.curtain = false } }
        if let tour { switch CommandLine.arguments[1] { case "--keys": DevTools.keys(self, tour); case "--sizes": DevTools.sizes(self, tour); default: DevTools.tour(self, tour) } }
    }
    private static let keys: [UInt16: Key] = [126: .up, 13: .up, 125: .down, 1: .down, 123: .left, 0: .left, 124: .right, 2: .right, 49: .boost, 36: .confirm, 76: .confirm, 53: .back, 15: .restart]
    private func key(_ e: NSEvent) -> Bool {
        guard window.isKeyWindow else { return false }
        if e.type == .flagsChanged { if e.keyCode == 56 || e.keyCode == 60 { _ = model.key(.drift, down: e.modifierFlags.contains(.shift)) }; return false }
        if e.modifierFlags.contains(.command) || e.modifierFlags.contains(.control) { return false }
        guard let k = AppDelegate.keys[e.keyCode] else { return e.type == .keyDown }
        return e.type == .keyDown && e.isARepeat ? true : model.key(k, down: e.type == .keyDown)
    }
    func windowDidResignKey(_ n: Notification) { if tour == nil { model.setPaused(true) } }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
}

let app = NSApplication.shared, args = CommandLine.arguments
if args.count > 2, ["--assets", "--selftest"].contains(args[1]) { args[1] == "--assets" ? DevTools.assets(args[2]) : DevTools.selftest(args[2]); exit(0) }
let delegate = AppDelegate(); if args.count > 2, ["--tour", "--keys", "--sizes"].contains(args[1]) { delegate.tour = args[2] }
app.delegate = delegate; app.setActivationPolicy(.regular)
let bar = NSMenu(), appItem = NSMenuItem(), winItem = NSMenuItem(), appMenu = NSMenu(), winMenu = NSMenu(title: "Window")
appMenu.addItem(withTitle: "About Kitten Kart", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""); appMenu.addItem(.separator())
appMenu.addItem(withTitle: "Hide Kitten Kart", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"); appMenu.addItem(withTitle: "Quit Kitten Kart", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
winMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"); winMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
let fs = winMenu.addItem(withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"); fs.keyEquivalentModifierMask = [.command, .control]
appItem.submenu = appMenu; winItem.submenu = winMenu; bar.addItem(appItem); bar.addItem(winItem); app.mainMenu = bar
app.run()
