import SwiftUI

/// Follows the Mac's Reduce Motion setting: slides and bounces become short fades.
enum Motion { static var calm = false; static func of(_ a: Animation) -> Animation { calm ? .easeInOut(duration: 0.18) : a } }
private struct CalmKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues { var calm: Bool { get { self[CalmKey.self] } set { self[CalmKey.self] = newValue } } }
extension View { func arrive(_ t: AnyTransition) -> some View { transition(Motion.calm ? .opacity : t) } }

// MARK: Keyboard

/// One key on the keyboard screen. `codes` are the physical keys that light it up.
struct KeySpec: Hashable { let label: String; var symbol: String? = nil; let codes: [UInt16]; var width: CGFloat = 40
    static let up = KeySpec(label: "Up arrow", symbol: "arrow.up", codes: [126]), down = KeySpec(label: "Down arrow", symbol: "arrow.down", codes: [125]), left = KeySpec(label: "Left arrow", symbol: "arrow.left", codes: [123]), right = KeySpec(label: "Right arrow", symbol: "arrow.right", codes: [124])
    static let w = KeySpec(label: "W", codes: [13]), a = KeySpec(label: "A", codes: [0]), s = KeySpec(label: "S", codes: [1]), d = KeySpec(label: "D", codes: [2]), r = KeySpec(label: "R", codes: [15]), m = KeySpec(label: "M", codes: [46]), f = KeySpec(label: "F", codes: [3]), h = KeySpec(label: "H", codes: [4]), c = KeySpec(label: "C", codes: [8]), q = KeySpec(label: "Q", codes: [12]), e = KeySpec(label: "E", codes: [14])
    static let shift = KeySpec(label: "shift", codes: [56, 60], width: 72), space = KeySpec(label: "space", codes: [49], width: 120), esc = KeySpec(label: "esc", codes: [53], width: 50), enter = KeySpec(label: "return", codes: [36, 76], width: 72)
    static let command = KeySpec(label: "Command", symbol: "command", codes: [54, 55]), control = KeySpec(label: "Control", symbol: "control", codes: [59, 62]), globe = KeySpec(label: "Globe", symbol: "globe", codes: [63]), option = KeySpec(label: "Option", symbol: "option", codes: [58, 61]), comma = KeySpec(label: ",", codes: [43]), question = KeySpec(label: "?", codes: [44])
    static func digit(_ n: Int) -> KeySpec { KeySpec(label: "\(n)", codes: [[18, 19, 20, 21][n - 1]]) }
}
/// Every shortcut in the game. The self-test checks this list against the key handling and the menu bar, so it can't go stale.
struct Shortcut: Identifiable { let keys: [KeySpec], title: String; var note: String? = nil, covers: [String] = []; var id: String { title }   // covers: the menu items this row stands for
    static let driving = [Shortcut(keys: [.shift], title: "Drift", note: "Hold through a bend, steering into it. In the air, a trick"), Shortcut(keys: [.space], title: "Boost", note: "Drifts, tricks and coins fill the tank"), Shortcut(keys: [.c], title: "Look behind"), Shortcut(keys: [.esc], title: "Pause", covers: ["Pause"]), Shortcut(keys: [.r], title: "Restart", note: "Hold for half a second")]
    static let menus = [Shortcut(keys: [.enter, KeySpec(label: "space", codes: [49], width: 84)], title: "Choose"), Shortcut(keys: [.esc], title: "Back"), Shortcut(keys: [.q, .e], title: "Previous or next tab", note: "In the garage, Free race and worlds"), Shortcut(keys: [.r], title: "Race again")]
    static let app = [Shortcut(keys: [.m], title: "Mute", covers: ["Mute"]), Shortcut(keys: [.globe, .f], title: "Full screen", note: "Or Control-Command-F", covers: ["Enter Full Screen"]), Shortcut(keys: [.command, .comma], title: "Settings", covers: ["Settings…"]), Shortcut(keys: [.command, .question], title: "This screen", covers: ["Kitty Kart Controls"]), Shortcut(keys: [.command, .r], title: "Restart now", covers: ["Restart"]), Shortcut(keys: [.command, .h], title: "Hide", note: "Add Option to hide others", covers: ["Hide Kitty Kart", "Hide Others"]), Shortcut(keys: [.command, .m], title: "Minimize", covers: ["Minimize"]), Shortcut(keys: [.command, .w], title: "Close", covers: ["Close"]), Shortcut(keys: [.command, .q], title: "Quit", covers: ["Quit Kitty Kart"])]
    static let sandbox = [Shortcut(keys: (1...4).map(KeySpec.digit), title: "Open a gift", note: "Full tank, shield, magnet, yarn")]
}

struct BigKey: View { let k: KeySpec; @Environment(AppModel.self) var app; @Environment(\.calm) var calm
    var body: some View { let on = !app.pressed.isDisjoint(with: k.codes)
        Group { if let s = k.symbol { Image(systemName: s).font(.system(size: 14, weight: .bold)) } else { Text(k.label).font(.round(k.label.count > 1 ? 13 : 16, .semibold)) } }
            .foregroundStyle(on ? Color(hex: 0x2A1E44) : .white).frame(width: k.width, height: 38)
            .background(on ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.13)), in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(on ? 1 : 0.3), lineWidth: 1) }
            .background { RoundedRectangle(cornerRadius: 10).fill(app.tint.opacity(on ? 0.9 : 0.35)).offset(y: on ? 1 : 3) }.offset(y: on ? 2 : 0).shadow(color: app.tint.opacity(on ? 0.9 : 0), radius: 10)
            .animation(.easeOut(duration: calm ? 0.01 : 0.09), value: on).accessibilityLabel(k.label) } }

/// All the keys, drawn as a keyboard. Press any of them to see it light up; nothing else happens while this is open.
struct ControlsView: View { @Environment(AppModel.self) var app; @State private var picked: GuideTab?
    var body: some View { if Device.touch { touch } else if app.padActive { controller } else { keyboard } }
    /// On the Mac, with a controller in hand: its buttons. Touching the keyboard shows the keys instead.
    private var controller: some View { VStack(alignment: .leading, spacing: 20) {
        HStack(spacing: 0) { IconButton(symbol: "chevron.left", label: "Back") { app.setControls(false) }; Text("Controls").font(.round(28, .black)).padding(.leading, 14); Spacer(); if let p = app.padName { Label(p, systemImage: "gamecontroller.fill").font(.round(15)).opacity(0.8).lineLimit(1) } }
        PadGuide()
    }.foregroundStyle(.white).padding(26).frame(width: 860).panel(34).measured("controls-panel") }
    /// iPhone and iPad: touch always; the keyboard's keys only with a keyboard attached, the controller's buttons only with one connected. It opens on whatever is in use.
    enum GuideTab: String, CaseIterable { case touch = "Touch", keyboard = "Keyboard", controller = "Controller" }
    private var tabs: [GuideTab] { [.touch] + (app.keyboardAttached ? [.keyboard] : []) + (app.padName != nil ? [.controller] : []) }
    private var shown: GuideTab { let t = picked ?? (app.padActive ? .controller : app.keyboardActive ? .keyboard : .touch); return tabs.contains(t) ? t : .touch }
    private var touch: some View { let c = app.compact
        return FitScreen { VStack(alignment: .leading, spacing: c ? 10 : 18) {
            HStack(spacing: 0) { IconButton(symbol: "chevron.left", label: "Back") { app.setControls(false) }
                Text("Controls").font(.round(28, .black)).padding(.leading, 14); Spacer(minLength: 16)
                if tabs.count > 1 { Picker("Show", selection: Binding(get: { shown }, set: { picked = $0 })) { ForEach(tabs, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).labelsHidden().frame(width: CGFloat(tabs.count)*112) } }
            switch shown {
            case .touch: TouchGuide()
            case .keyboard: HStack(alignment: .top, spacing: 14) { driving.frame(maxWidth: .infinity); VStack(spacing: 14) { menus; group("Shortcuts", "command") { ForEach(Shortcut.app.filter { ["Mute", "Settings", "Restart now"].contains($0.title) }) { row($0, tight: true) } } }.frame(maxWidth: .infinity) }.fixedSize(horizontal: false, vertical: true) // two even columns, their boxes ending on one line
            case .controller: PadGuide()
            }
        }.foregroundStyle(.white).padding(c ? 16 : 26).frame(width: c ? 820 : 900).panel(34) } }
    private var driving: some View { group("Driving", "steeringwheel") {
        HStack(alignment: .bottom, spacing: 22) { cluster(.up, .left, .down, .right); Text("or").font(.round(13, .medium)).opacity(0.6).padding(.bottom, 9); cluster(.w, .a, .s, .d) }
        Text("Steer, accelerate and brake").font(.round(14, .semibold)).padding(.bottom, 4)
        ForEach(Shortcut.driving) { row($0) }; if app.sandbox { ForEach(Shortcut.sandbox) { row($0) } } } }
    private var menus: some View { group("Menus", "list.bullet") { HStack(spacing: 10) { HStack(spacing: 4) { ForEach([KeySpec.left, .up, .down, .right], id: \.self) { BigKey(k: $0) } }; Text("Move").font(.round(14, .semibold)) }; ForEach(Shortcut.menus) { row($0) } } }
    private var keyboard: some View { ZStack {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 0) { IconButton(symbol: "chevron.left", label: "Back") { app.setControls(false) }; Text("Controls").font(.round(28, .black)).padding(.leading, 14); Spacer() }
            HStack(alignment: .top, spacing: 16) {
                driving.frame(width: 380)
                VStack(spacing: 16) { menus }.frame(width: 290)
                group("App", "macwindow") { ForEach(Shortcut.app) { row($0, tight: true) } }.frame(width: 284)
            }
            if let p = app.padName { HStack(spacing: 15) { Label(p, systemImage: "gamecontroller.fill").font(.round(14)).foregroundStyle(.white.opacity(0.85)).lineLimit(1); ForEach(ControlsView.pad, id: \.1) { a, t in HStack(spacing: 7) { if let s = app.padSymbols[a] { Image(systemName: s).font(.system(size: 21, weight: .semibold)) }; Text(t).font(.round(14, .semibold)) }.fixedSize() }; Spacer(minLength: 0) }.padding(.horizontal, 18).frame(width: 986, height: 52).background(.white.opacity(0.07), in: .capsule) }
        }.foregroundStyle(.white).padding(26).fixedSize().panel(34).measured("controls-panel").scaleEffect(app.compact ? 0.84 : 1) }.ignoresSafeArea() }
    static let pad: [(Hint.Act, String)] = [(.steer, "Steer"), (.drive, "Accelerate"), (.brake, "Brake"), (.drift, "Drift and tricks"), (.boost, "Boost"), (.look, "Look behind"), (.pause, "Pause")]
    private func group<V: View>(_ t: String, _ s: String, @ViewBuilder _ v: () -> V) -> some View { VStack(alignment: .leading, spacing: 12) { Label(t, systemImage: s).font(.round(16)).foregroundStyle(.white.opacity(0.85)); v() }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white.opacity(0.07), in: .rect(cornerRadius: 24)) } // boxes side by side grow to the same height
    private func cluster(_ u: KeySpec, _ l: KeySpec, _ d: KeySpec, _ r: KeySpec) -> some View { VStack(spacing: 6) { BigKey(k: u); HStack(spacing: 6) { BigKey(k: l); BigKey(k: d); BigKey(k: r) } } }
    private func row(_ s: Shortcut, tight: Bool = false) -> some View { HStack(spacing: 12) { HStack(spacing: 4) { ForEach(s.keys, id: \.self) { BigKey(k: $0) } }; VStack(alignment: .leading, spacing: 1) { Text(s.title).font(.round(14, .semibold)); if let n = s.note { Text(n).font(.round(12, .medium)).opacity(0.7) } }.fixedSize(horizontal: false, vertical: true) } } // a long note wraps inside its box instead of pushing it wider
}

/// On a touch screen: what each thumb does, then the controller's buttons if one is connected.
struct TouchGuide: View { @Environment(AppModel.self) var app
    var body: some View { let c = app.compact, t = app.touchPrefs, other = t.leftHanded ? "right" : "left"
            HStack(alignment: .top, spacing: 14) {
                group("How to play", "hand.tap.fill") {
                    if t.tilt { item("steeringwheel", "Steer", "Turn the \(Device.phone ? "phone" : "iPad") like a wheel. Held level is straight") }
                    else { item("arrow.left.and.right", "Steer", "Put your \(other) thumb down anywhere on the \(other) half of the screen, then slide it") }
                    item("arrow.up", "Drive", "Your kart drives itself")
                    item("sparkles", "Drift", t.tilt ? "Hold through a bend, turning into it. Tap it in the air for a trick" : "Hold through a bend, steering into it. Tap it in the air for a trick. Let go by sliding onto Boost")
                    item("flame.fill", "Boost", "The ring round it is your tank. Hold it just before GO for a rocket start")
                    item("chevron.down", "Brake", "Hold to slow down, and to reverse")
                }
                group("Options", "slider.horizontal.3") { options(t) }.frame(width: c ? 330 : 360)
            }.fixedSize(horizontal: false, vertical: true)   // as tall as the longer column, not the whole screen
    }
    /// What the thumbs can change: steering by stick or tilt, how sharp tilt is, which side the buttons are on, their size, and vibration.
    @ViewBuilder private func options(_ t: TouchPrefs) -> some View { let c = app.compact
        VStack(alignment: .leading, spacing: c ? 6 : 10) {
            row("Steering") { Picker("Steering", selection: Binding(get: { t.tilt }, set: { v in app.setTouch { $0.tilt = v } })) { Text("Stick").tag(false); Text("Tilt").tag(true) }.pickerStyle(.segmented).frame(width: 150) }
            row("Tilt sensitivity") { Slider(value: Binding(get: { t.sensitivity }, set: { v in app.setTouch { $0.sensitivity = v } }), in: 0...1).tint(app.tint).frame(width: 150).accessibilityLabel("Tilt sensitivity") }.disabled(!t.tilt).opacity(t.tilt ? 1 : 0.45)
            row("Left-handed") { toggle(t.leftHanded) { v in app.setTouch { $0.leftHanded = v } } }
            row("Button size") { Slider(value: Binding(get: { t.size }, set: { v in app.setTouch { $0.size = v } }), in: 0.85...1.25).tint(app.tint).frame(width: 150).accessibilityLabel("Button size") }
            row("Vibration") { toggle(t.vibration) { v in app.setTouch { $0.vibration = v } } }
            row("Steering assist") { toggle(app.assisted) { app.setAssist($0) } }
        }.font(.round(15, .semibold))
    }
    private func row<V: View>(_ t: String, @ViewBuilder _ v: () -> V) -> some View { HStack { Text(t).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 8); v() }.frame(minHeight: app.compact ? 40 : 44) }
    private func toggle(_ on: Bool, _ f: @escaping (Bool) -> Void) -> some View { Toggle("", isOn: Binding(get: { on }, set: f)).labelsHidden().toggleStyle(.switch).tint(app.tint) }
    private func group<V: View>(_ t: String, _ s: String, @ViewBuilder _ v: () -> V) -> some View { VStack(alignment: .leading, spacing: app.compact ? 8 : 12) { Label(t, systemImage: s).font(.round(16)).foregroundStyle(.white.opacity(0.85)); v() }.padding(app.compact ? 12 : 18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white.opacity(0.07), in: .rect(cornerRadius: 24)) }
    private func item(_ s: String, _ t: String, _ note: String) -> some View { let c = app.compact
        return HStack(spacing: 12) { Image(systemName: s).font(.system(size: c ? 15 : 17, weight: .heavy)).frame(width: c ? 38 : 46, height: c ? 38 : 46).background(.white.opacity(0.14), in: .circle).overlay { Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1) }; VStack(alignment: .leading, spacing: 1) { Text(t).font(.round(15, .bold)); Text(note).font(.round(12, .medium)).opacity(0.75).lineLimit(2).fixedSize(horizontal: false, vertical: true) } } }
}

/// The connected controller's buttons, drawn as that controller names them, for racing and for the menus.
struct PadGuide: View { @Environment(AppModel.self) var app
    var body: some View { let c = app.compact
        HStack(alignment: .top, spacing: 14) {
            group("Racing", "flag.checkered") { LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: c ? 10 : 14) { ForEach(ControlsView.pad, id: \.1) { a, t in item(a, t) } } }
            group("Menus", "list.bullet") { VStack(alignment: .leading, spacing: c ? 10 : 14) { item(.steer, "Move, or the D-pad"); item(.confirm, "Choose"); item(.back, "Back"); HStack(spacing: 6) { item(.prev, ""); item(.next, "Change tab") }; item(.restart, "Try again"); item(.pause, "Pause and resume") } }.frame(width: c ? 270 : 300)
        }.fixedSize(horizontal: false, vertical: true) }
    private func item(_ a: Hint.Act, _ t: String) -> some View { HStack(spacing: 12) { Image(systemName: app.padSymbols[a] ?? "gamecontroller.fill").font(.system(size: 24, weight: .semibold)).frame(width: 34); Text(t).font(.round(15, .semibold)).lineLimit(1).minimumScaleFactor(0.8) }.frame(minHeight: 34) }
    private func group<V: View>(_ t: String, _ s: String, @ViewBuilder _ v: () -> V) -> some View { VStack(alignment: .leading, spacing: 12) { Label(t, systemImage: s).font(.round(16)).foregroundStyle(.white.opacity(0.85)); v() }.padding(app.compact ? 14 : 18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white.opacity(0.07), in: .rect(cornerRadius: 24)) }
}

// MARK: Settings

enum SettingsRow: Int, CaseIterable { case mute, music, effects, controls, pedals, assist, look, discord, sandbox, reset }
struct SettingsView: View { @Environment(AppModel.self) var app
    var body: some View { @Bindable var app = app
        ZStack {
            VStack(alignment: .leading, spacing: 4) { HStack { Text("Settings").font(.round(30, .black)); Spacer(); IconButton(symbol: "xmark", label: "Close") { app.setSettings(false) } }.padding(.horizontal, 14).padding(.bottom, app.compact ? 4 : 10)
                rows
            }.font(.round(16, .semibold)).foregroundStyle(.white).padding(16).padding(.vertical, app.compact ? 2 : 8).frame(width: 500).panel(34).measured("settings-panel").onChange(of: app.save.music) { app.volumesChanged() }.onChange(of: app.save.effects) { app.volumesChanged() } }.ignoresSafeArea() }
    /// On a phone the rows scroll, following the highlight when it's moved with keys or a controller.
    @ViewBuilder private var rows: some View {
        if app.compact { ScrollViewReader { r in ScrollView { list }.frame(height: 340).scrollIndicators(.visible).onChange(of: app.settingsIndex) { _, i in withAnimation(.easeOut(duration: 0.2)) { r.scrollTo(i, anchor: .center) } } } } else { list }
    }
    private var list: some View { @Bindable var app = app
        return VStack(alignment: .leading, spacing: 4) {
                line(.mute, "Mute", nil, "speaker.slash.fill") { toggle(Binding(get: { app.muted }, set: { app.setMuted($0) })) }
                Group { line(.music, "Music", nil, "music.note") { Slider(value: $app.save.music).tint(app.tint).frame(width: 220).accessibilityLabel("Music") }; line(.effects, "Effects", nil, "speaker.wave.2.fill") { Slider(value: $app.save.effects).tint(app.tint).frame(width: 220).accessibilityLabel("Effects") } }.opacity(app.muted ? 0.5 : 1)
                Button { app.setControls(true) } label: { line(.controls, "Controls", nil, Device.touch ? "hand.tap.fill" : app.padActive ? "gamecontroller.fill" : "keyboard.fill") { Image(systemName: "chevron.right").font(.system(size: 14, weight: .heavy)).opacity(0.7) } }.buttonStyle(.plain)
                if app.padName != nil { line(.pedals, "Drive with", app.padTriggers ? "Shoulder buttons drift" : "Triggers drift and boost", "gamecontroller.fill") {
                    Picker("Drive with", selection: Binding(get: { app.padTriggers }, set: { app.setPadTriggers($0) })) { Text("Buttons").tag(false); Text("Triggers").tag(true) }.pickerStyle(.segmented).labelsHidden().frame(width: 180) } }
                line(.assist, "Steering assist", "Eases you back onto the road near its edge", "steeringwheel") { toggle(Binding(get: { app.assisted }, set: { app.setAssist($0) })) }
                line(.look, "Look", nil, "paintpalette.fill") { HStack(spacing: 10) {
                    IconButton(symbol: "chevron.left", label: "Previous look") { app.setLook(app.look.id - 1) }
                    LookSwatch(look: app.look).frame(width: 30, height: 30); Text(app.look.name).frame(width: 96).lineLimit(1).minimumScaleFactor(0.8).contentTransition(.opacity)
                    IconButton(symbol: "chevron.right", label: "Next look") { app.setLook(app.look.id + 1) } }.accessibilityElement(children: .contain).accessibilityValue(app.look.name) }
                if app.discordReady { line(.discord, "Show on Discord", app.discord.note, "person.2.wave.2.fill") { toggle(Binding(get: { app.discordOn }, set: { app.setDiscord($0) })) } }
                line(.sandbox, "Sandbox", app.inRace ? "Leave the race to change this" : "Try everything for free. Nothing here is saved.", "shippingbox.fill") { toggle(Binding(get: { app.sandbox }, set: { app.setSandbox($0) })).disabled(app.inRace) }.opacity(app.inRace ? 0.6 : 1)
                Button { app.askReset() } label: { line(.reset, "Reset game", app.inRace ? "Leave the race to do this" : app.sandbox ? "Turn off Sandbox to do this" : "Erase all progress and start again", "arrow.counterclockwise") { Image(systemName: "chevron.right").font(.system(size: 14, weight: .heavy)).opacity(0.7) } }.buttonStyle(.plain).disabled(!app.canReset).opacity(app.canReset ? 1 : 0.6)
        }
    }
    private func toggle(_ b: Binding<Bool>) -> some View { Toggle("", isOn: b).labelsHidden().toggleStyle(.switch).tint(app.tint) }
    private func line<V: View>(_ r: SettingsRow, _ t: String, _ note: String?, _ s: String, @ViewBuilder _ v: () -> V) -> some View {
        HStack(spacing: 14) { Image(systemName: s).frame(width: 26); VStack(alignment: .leading, spacing: 2) { Text(t); if let note { Text(note).font(.round(12, .medium)).opacity(0.7).fixedSize(horizontal: false, vertical: true) } }; Spacer(minLength: 12); v() }
            .padding(.horizontal, 14).frame(minHeight: 54).contentShape(.rect).background(.white.opacity(app.focusShown && app.settingsIndex == r.rawValue ? 0.14 : 0), in: .rect(cornerRadius: 18)).id(r.rawValue).onContinuousHover { if case .active = $0 { app.point(settings: r.rawValue) } }.accessibilityElement(children: .contain)
    } }

/// Asks before erasing anything. Cancel is highlighted first, so a stray Return changes nothing.
struct ResetView: View { @Environment(AppModel.self) var app
    var body: some View { ZStack {
        VStack(spacing: 14) { Text("Reset the game?").font(.round(28, .black)).panelTitle(28); Text("This erases your coins, stars, unlocks and records. Your settings stay as they are.").font(.round(15, .medium)).opacity(0.85); Text("You can't undo this.").font(.round(15)); HStack(spacing: 12) { choice(0, "Cancel", app.tint) { app.cancelReset() }; choice(1, "Reset game", Color(hex: 0xE0405A)) { app.resetGame() } }.padding(.top, 8) }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).foregroundStyle(.white).padding(28).frame(width: 440).panel(34).measured("reset-panel").accessibilityAddTraits(.isModal) }.ignoresSafeArea() }
    private func choice(_ i: Int, _ t: String, _ c: Color, _ f: @escaping () -> Void) -> some View { let on = app.focusShown ? app.resetIndex == i : i == 1 // with a finger: Reset is red, as iOS shows a destructive button, and Cancel plain
        return Button(action: f) { Text(t).font(.round(17)).frame(maxWidth: .infinity).frame(height: 50).background { Capsule().fill(.white.opacity(0.13)); Capsule().fill(c.opacity(0.9)).opacity(on ? 1 : 0) }.contentShape(.capsule) }.buttonStyle(.plain).onContinuousHover { if case .active = $0 { app.point(reset: i) } }.animation(Motion.of(.easeOut(duration: 0.15)), value: on) } }

// MARK: Sandbox

/// Always on screen while Sandbox is on, so it's never mistaken for real progress.
struct SandboxBadge: View { @Environment(AppModel.self) var app; @State private var rate = 0
    var body: some View { HStack(spacing: 8) { Image(systemName: "shippingbox.fill"); Text("Sandbox"); if app.showRate { Text("\(rate) fps").monospacedDigit().opacity(0.8) } }.font(.round(14)).foregroundStyle(Color(hex: 0x2A1E44)).padding(.horizontal, 14).frame(height: 30).background(Color(hex: 0xFFE9A8), in: .capsule).shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .task { while !Task.isCancelled { let f = app.game.frames, t = Date(); try? await Task.sleep(for: .milliseconds(500)); rate = Int((Double(app.game.frames - f)/Date().timeIntervalSince(t)).rounded()) } } } }
/// Testing tools, beside the pause menu.
struct SandboxTools: View { @Environment(AppModel.self) var app
    var body: some View { @Bindable var app = app
        VStack(alignment: .leading, spacing: 14) {
            Label("Sandbox", systemImage: "shippingbox.fill").font(.round(20, .black))
            if !app.toolsLive { Label(app.hud.time == 0 ? "Available once the race starts" : "The race is over", systemImage: app.hud.time == 0 ? "clock" : "flag.checkered").font(.round(13, .semibold)).opacity(0.8) }
            Group {
                section("Open a gift") { HStack(spacing: 8) { ForEach(Array(Gift.allCases.enumerated()), id: \.offset) { i, g in chip(["fuelpump.fill","shield.fill","dot.radiowaves.left.and.right","circle.dotted.circle"][i], ["Full tank","Shield","Magnet","Yarn"][i]) { app.sandboxRun { $0.open(g, $0.player) } } } } }
                if app.racing.kind != .rush { wide("Skip to the last lap", "forward.end.fill") { app.sandboxRun { $0.skipToLastLap() } } }
                if app.racing.kind != .free { section(app.racing.kind == .race ? "Finish in place" : "Finish with stars") { HStack(spacing: 8) { ForEach(app.racing.kind == .race ? Array(0..<6) : [3, 2, 1, 0], id: \.self) { n in chip(nil, app.racing.kind == .race ? "\(n + 1)" : "\(n)") { let race = app.racing.kind == .race; app.sandboxRun { race ? $0.finishNow(place: n) : $0.finishNow(stars: n) } } } } } }
            }.disabled(!app.toolsLive).opacity(app.toolsLive ? 1 : 0.4)
            Toggle(isOn: $app.fullTank) { Text("Keep the tank full").frame(maxWidth: .infinity, alignment: .leading) }.onChange(of: app.fullTank) { let on = app.fullTank; app.game.run { $0.fullTank = on } }; Toggle(isOn: $app.showRate) { Text("Show the frame rate").frame(maxWidth: .infinity, alignment: .leading) }
        }.font(.round(14, .semibold)).toggleStyle(.switch).tint(app.tint).foregroundStyle(.white).padding(22).frame(width: 330).panel(30) }
    private func section<V: View>(_ t: String, @ViewBuilder _ v: () -> V) -> some View { VStack(alignment: .leading, spacing: 8) { Text(t).font(.round(13, .semibold)).opacity(0.75); v() } }
    private func chip(_ s: String?, _ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Group { if let s { VStack(spacing: 3) { Image(systemName: s).font(.system(size: 17, weight: .bold)); Text(t).font(.round(10, .semibold)).lineLimit(1).minimumScaleFactor(0.8).opacity(0.85) } } else { Text(t).font(.round(16)) } }.frame(maxWidth: .infinity).frame(height: s == nil ? 42 : 52).background(.white.opacity(0.13), in: .rect(cornerRadius: 13)).contentShape(.rect) }.buttonStyle(.plain).modifier(HoverLight()).help(t).accessibilityLabel(t) }
    private func wide(_ t: String, _ s: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Label(t, systemImage: s).frame(maxWidth: .infinity).frame(height: 42).background(.white.opacity(0.13), in: .rect(cornerRadius: 13)).contentShape(.rect) }.buttonStyle(.plain).modifier(HoverLight()) }
}
/// Fills while R is held, so a stray tap beside the driving keys never throws a race away.
struct RestartHold: View { @Environment(AppModel.self) var app
    var body: some View { HStack(spacing: 12) { ZStack { Circle().stroke(.white.opacity(0.25), lineWidth: 5); TimelineView(.animation) { t in Circle().trim(from: 0, to: app.restartSince.map { min(1, max(0.001, t.date.timeIntervalSince($0)/0.5)) } ?? 0).stroke(.white, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)) }; Text("R").font(.round(14)) }.frame(width: 36, height: 36); Text("Hold to restart").font(.round(17)) }.foregroundStyle(.white).padding(.leading, 12).padding(.trailing, 20).frame(height: 56).glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.38)), in: .capsule) } }

/// A little ball drawn in a look, so the Settings row shows what it does.
struct LookSwatch: View { let look: Look
    var body: some View { let c = Color(hex: 0xFF8FC3), d = Color(hex: 0xC2508C)
        ZStack { switch look.id {
            case 1: Circle().fill(c); Circle().trim(from: 0, to: 0.5).rotation(.degrees(25)).fill(d) ; Circle().stroke(Color(hex: 0x2A1830), lineWidth: 2.6) // two tones, bold line
            case 2: Circle().fill(RadialGradient(colors: [Color(hex: 0xF6D4E2), Color(hex: 0xD8A9BE)], center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: 18)); Circle().stroke(Color(hex: 0x7A5138), lineWidth: 1) // quiet pastel, pencil brown
            case 3: Circle().fill(RadialGradient(colors: [c, d], center: .init(x: 0.4, y: 0.35), startRadius: 2, endRadius: 17)); Ellipse().fill(.white.opacity(0.85)).frame(width: 8, height: 5).offset(x: -5, y: -7) // glossy, no line
            case 9: Circle().fill(AngularGradient(colors: [Color(hex: 0xFFE3EF), Color(hex: 0xE2F7EE), Color(hex: 0xE9E2FF), Color(hex: 0xFFE3EF)], center: .center)); Circle().fill(RadialGradient(colors: [.white.opacity(0.9), .clear], center: .init(x: 0.36, y: 0.3), startRadius: 1, endRadius: 12)) // pearly pastels, no line
            case 5: Circle().fill(Color(hex: 0xFFB3D4).opacity(0.85)).padding(1).offset(x: 1); Circle().fill(Color(hex: 0xF27BAF).opacity(0.45)).frame(width: 17, height: 15).offset(x: 4, y: 4).blur(radius: 1.5); Ellipse().stroke(Color(hex: 0xD1568F).opacity(0.7), lineWidth: 1.4).padding(1.5).rotationEffect(.degrees(20)) // a wash, pooled at the edge
            case 6: Canvas { g, sz in let n = 6, w = sz.width/CGFloat(n); for y in 0..<n { for x in 0..<n { let dx = (CGFloat(x) + 0.5)/CGFloat(n) - 0.5, dy = (CGFloat(y) + 0.5)/CGFloat(n) - 0.5; guard dx*dx + dy*dy < 0.25 else { continue }; g.fill(Path(CGRect(x: CGFloat(x)*w, y: CGFloat(y)*w, width: w + 0.3, height: w + 0.3)), with: .color(dx + dy < -0.15 ? Color(hex: 0xFFB3D8) : dx + dy < 0.25 ? c : d)) } } } // big square pixels
            case 7: Canvas { g, sz in for (k, col) in [Color(hex: 0x1F8FD0), Color(hex: 0xFF4AA8)].enumerated() { let o = CGFloat(k)*1.6; for y in stride(from: 1.5, to: sz.height, by: 4) { for x in stride(from: 1.5, to: sz.width, by: 4) { let dx = x/sz.width - 0.5, dy = y/sz.height - 0.5; guard dx*dx + dy*dy < 0.22 else { continue }; let r = k == 0 ? 0.6 + max(0, dx + dy)*3 : 1.4; g.fill(Path(ellipseIn: CGRect(x: x + o - r, y: y + o - r, width: r*2, height: r*2)), with: .color(col.opacity(0.9))) } } } } // halftone inks, out of register
            case 8: Circle().fill(RadialGradient(colors: [Color(hex: 0xC2185B), Color(hex: 0xFF5FA2).opacity(0.75), Color(hex: 0xFFD1E6).opacity(0.6)], center: .center, startRadius: 1, endRadius: 15)); Circle().stroke(.white.opacity(0.8), lineWidth: 1.6).blur(radius: 0.6).padding(1); Circle().fill(.white.opacity(0.9)).frame(width: 3.5, height: 3.5).offset(x: -6, y: -6) // deep candy, glowing edge
            case 4: Circle().fill(Color(hex: 0xFF3FA4)); Circle().stroke(Color(hex: 0xFFE3F4), lineWidth: 2).blur(radius: 1.2).padding(1.5); Circle().stroke(Color(hex: 0x9A0F5A), lineWidth: 2.2) // bright, glowing rim, deep line
            default: Circle().fill(RadialGradient(colors: [c, d.opacity(0.9)], center: .init(x: 0.35, y: 0.3), startRadius: 2, endRadius: 20)); Circle().stroke(Color(hex: 0x6B3A63), lineWidth: 1.4) // soft, plum line
        } }.accessibilityHidden(true)
    }
}
