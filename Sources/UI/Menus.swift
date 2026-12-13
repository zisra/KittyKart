import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) var app
    var body: some View {
        ZStack {
            if Measure.on { Color.clear.ignoresSafeArea().measured("screen").allowsHitTesting(false) } // the whole window, title bar and home indicator included
            if app.look.paper > 0 { Paper().opacity(Double(app.look.paper)).allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea() } // Storybook's page, over the world and under the menus
            switch app.screen {
            case .home: HomeView().arrive(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            case .worlds: WorldsView().arrive(.opacity.combined(with: .scale(scale: 1.04)))
            case .garage: GarageView().arrive(.move(edge: .trailing).combined(with: .opacity))
            case .race: RaceView().transition(.opacity)
            case .results: if let o = app.outcome { if o.spec.kind == .free { FreeResultsView(o: o).arrive(.move(edge: .trailing).combined(with: .opacity)) } else { ResultsView(o: o).arrive(.move(edge: .trailing).combined(with: .opacity)) } }
            case .free: FreeView().arrive(.opacity.combined(with: .scale(scale: 1.04)))
            }
            if let u = app.unlock { UnlockView(u: u).id(u.name).transition(.opacity) }
            if app.paused { PauseView().transition(.opacity) }
            // One dim behind Settings, Keyboard controls and Reset. It only fades, and stays put while moving between them; the panels scale in on top
            if app.settings || app.controls { Color(hex: 0x140F2C).opacity(0.4).onTapGesture { if app.controls { app.setControls(false) } else if app.askingReset { app.cancelReset() } else { app.setSettings(false) } }.transition(.opacity) }
            if app.askingReset { ResetView().arrive(.opacity.combined(with: .scale(scale: 0.94))) }
            if app.settings && !app.controls && !app.askingReset { SettingsView().arrive(.opacity.combined(with: .scale(scale: 0.94))) }
            if app.controls { ControlsView().arrive(.opacity.combined(with: .scale(scale: 0.94))) }
            Curtain(closed: app.curtain)
            VStack(spacing: 10) { if app.sandbox { SandboxBadge().arrive(.move(edge: .top).combined(with: .opacity)) }; if app.soundNotice { SoundNotice().arrive(.move(edge: .top).combined(with: .opacity)) }; Spacer() }.padding(.top, 24 + app.topInset + app.edges.top).allowsHitTesting(false)
        }
        .environment(\.calm, app.calm).environment(\.colorScheme, .dark).frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea().measureRoot()
    }
}

struct SoundNotice: View { @Environment(AppModel.self) var app
    var body: some View { HStack(spacing: 10) { Image(systemName: app.muted ? "speaker.slash.fill" : "speaker.wave.2.fill").contentTransition(.symbolEffect(.replace)).frame(width: 24); Text(app.muted ? "Muted" : "Sound on"); if !app.touchActive { Keycap("M") } }.font(.round(16)).foregroundStyle(.white).padding(.leading, 16).padding(.trailing, 10).frame(height: 42).glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.38)), in: .capsule).accessibilityElement(children: .combine) } }

/// An iris that closes between scenes.
struct Iris: Shape { var open: CGFloat; var animatableData: CGFloat { get { open } set { open = newValue } }
    func path(in r: CGRect) -> Path { var p = Path(r); let q = hypot(r.width, r.height)*0.52*max(0, open); p.addEllipse(in: CGRect(x: r.midX - q, y: r.midY - q, width: q*2, height: q*2)); return p } }
/// Covers the screen between places. At launch it carries the logo in the player's colors; after that, the world you're heading to in its own.
struct Curtain: View { let closed: Bool; @Environment(AppModel.self) var app
    var body: some View { let t = app.theme; ZStack {
        Iris(open: closed || app.calm ? 0 : 1).fill(LinearGradient(colors: app.launching ? [app.tint, app.tint2] : [Color(hex: t.accent), Color(hex: t.accent2)], startPoint: .topLeading, endPoint: .bottomTrailing), style: FillStyle(eoFill: true)).opacity(app.calm && !closed ? 0 : 1)
        Group { if app.launching { Logo(tint: app.tint, tint2: app.tint2, width: 500) } else { VStack(spacing: 16) { BowShape().frame(width: 118, height: 82); Text(t.name).font(.round(26)) } } }.foregroundStyle(.white).opacity(closed ? 1 : 0).scaleEffect(closed || app.calm ? 1 : 1.5)
    }.allowsHitTesting(closed).accessibilityHidden(!closed).ignoresSafeArea() } }

struct HomeView: View { @Environment(AppModel.self) var app
    var body: some View { if app.compact { phone } else { wide } }
    /// A phone, held in both hands: the big Race button and the missions under the right thumb, everything else under the left.
    private var phone: some View { let v = 14 + app.topInset + app.edges.top // one gap at the top and the bottom of the screen; the home indicator's strip in the middle is clear of both columns
        return ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.55), location: 0), .init(color: .clear, location: 0.45)], startPoint: .leading, endPoint: .trailing).allowsHitTesting(false)
            LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: Color(hex: 0x140F2C).opacity(0.45), location: 1)], startPoint: .leading, endPoint: .trailing).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) { Spacer(minLength: 0) // the logo and the buttons, as one block, in the middle of the screen's height
                Logo(tint: app.tint, tint2: app.tint2, width: Logo.spanning(236)).padding(.leading, -Logo.margin(Logo.spanning(236))).padding(.top, -Logo.margin(Logo.spanning(236))).measured("home-logo") // exactly over the buttons: the same left edge and the same width; the art's empty top margin is trimmed too, so the gaps above and below are even
                Spacer().frame(height: 18)
                GlassEffectContainer(spacing: 10) { VStack(alignment: .leading, spacing: 10) {
                    MenuButton(title: "Free race", symbol: "flag.2.crossed.fill", selected: app.focusShown && app.homeIndex == 1, tint: app.tint, width: 236, point: { app.point(home: 1) }) { app.homeAction(1) }
                    MenuButton(title: "Garage", symbol: "wrench.and.screwdriver.fill", selected: app.focusShown && app.homeIndex == 2, tint: app.tint, width: 236, point: { app.point(home: 2) }) { app.homeAction(2) }
                    MenuButton(title: "Settings", symbol: "slider.horizontal.3", selected: app.focusShown && app.homeIndex == 3, tint: app.tint, width: 236, point: { app.point(home: 3) }) { app.homeAction(3) }
                } }.measured("home-buttons")
                Spacer(minLength: 0)
            }.padding(.horizontal, 26).padding(.vertical, v).frame(maxWidth: .infinity, alignment: .leading).safe(app, top: false, bottom: false)
            VStack(alignment: .trailing, spacing: 8) {
                Wallet(); Spacer(minLength: 6)
                GlassEffectContainer(spacing: 8) { VStack(alignment: .trailing, spacing: 8) { ForEach(app.save.missions) { MissionCard(m: $0) } } }
                RaceButton(selected: app.focusShown && app.homeIndex == 0).measured("race-button").padding(.top, 6)
            }.padding(.horizontal, 18).padding(.vertical, v).frame(maxWidth: .infinity, alignment: .trailing).safe(app, top: false, bottom: false) // the wallet as far from the top as Race is from the bottom
        }
    }
    private var wide: some View { let c = app.compact
        return ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.62), location: 0), .init(color: .clear, location: 0.55)], startPoint: .leading, endPoint: .trailing).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Logo(tint: app.tint, tint2: app.tint2, width: c ? Logo.spanning(270) : 400).padding(.leading, -Logo.margin(c ? Logo.spanning(270) : 400)).measured("home-logo") // small: as wide as the buttons; big: a bigger title, on their left edge
                Spacer().frame(height: c ? 14 : 22)
                GlassEffectContainer(spacing: 12) { VStack(alignment: .leading, spacing: c ? 10 : 12) {
                    MenuButton(title: "Race", symbol: "flag.checkered", selected: app.focusShown && app.homeIndex == 0, tint: app.tint, point: { app.point(home: 0) }) { app.homeAction(0) }
                    MenuButton(title: "Free race", symbol: "flag.2.crossed.fill", selected: app.focusShown && app.homeIndex == 1, tint: app.tint, point: { app.point(home: 1) }) { app.homeAction(1) }
                    MenuButton(title: "Garage", symbol: "wrench.and.screwdriver.fill", selected: app.focusShown && app.homeIndex == 2, tint: app.tint, point: { app.point(home: 2) }) { app.homeAction(2) }
                    MenuButton(title: "Settings", symbol: "slider.horizontal.3", selected: app.focusShown && app.homeIndex == 3, tint: app.tint, point: { app.point(home: 3) }) { app.homeAction(3) }
                } }.measured("home-buttons")
                Spacer()
                if !c { VStack(alignment: .leading, spacing: 12) { Text("Missions").font(.round(15, .semibold)).foregroundStyle(.white.opacity(0.8)).legible()
                    GlassEffectContainer(spacing: 12) { HStack(spacing: 12) { ForEach(app.save.missions) { MissionCard(m: $0) } } } } }
            }.padding(.horizontal, c ? 26 : 54).padding(.bottom, c ? 4 : 38).padding(.top, c ? 8 : 40).frame(maxWidth: .infinity, alignment: .leading).safe(app)
            VStack(alignment: .trailing, spacing: 8) { HStack { Spacer(); Wallet() }; Spacer()
                // A phone has no room under the menu, so the missions stand at the side
                if c { Text("Missions").font(.round(15, .semibold)).foregroundStyle(.white.opacity(0.8)).legible(); GlassEffectContainer(spacing: 8) { VStack(alignment: .trailing, spacing: 8) { ForEach(app.save.missions) { MissionCard(m: $0) } } } }
            }.padding(c ? 18 : 24).safe(app)
        }
    } }
/// The phone's main button: big, under the right thumb, saying which race it leads to. The worlds open on that race, so it's Race then Start.
struct RaceButton: View { var selected: Bool; @Environment(AppModel.self) var app
    var body: some View { let w = app.save.worldOpen(app.save.world) ? app.save.world : 0, e = EventKind(rawValue: app.save.nextEvent(in: w)) ?? .race
        Button { app.homeAction(0) } label: {
            HStack(spacing: 14) { Image(systemName: "flag.checkered").font(.system(size: 22, weight: .bold))
                VStack(alignment: .leading, spacing: 1) { Text("Race").font(.round(25, .black)); Text("\(Theme.all[w].name) · \(e.title)").font(.round(13, .semibold)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7) }
                Spacer(minLength: 4); Image(systemName: "chevron.right").font(.system(size: 16, weight: .heavy)) }
            .foregroundStyle(.white).padding(.horizontal, 20).frame(width: 350, height: 74).background { Capsule().fill(LinearGradient(colors: [app.tint, app.tint2], startPoint: .leading, endPoint: .trailing)) }
            .overlay { Capsule().strokeBorder(.white.opacity(selected ? 0.95 : 0.35), lineWidth: selected ? 3 : 1.5) }.contentShape(.capsule) }
        .buttonStyle(.plain).shadow(color: app.tint.opacity(0.45), radius: 14, y: 4).scaleEffect(selected ? 1.03 : 1).animation(Motion.of(.spring(duration: 0.2, bounce: 0.3)), value: selected)
        .onContinuousHover { if case .active = $0 { app.point(home: 0) } }.accessibilityLabel("Race, \(Theme.all[w].name), \(e.title)") } }
struct MissionCard: View { let m: Mission; @Environment(AppModel.self) var app
    var body: some View { HStack(spacing: 12) {
        ZStack { Circle().stroke(.white.opacity(0.18), lineWidth: 4); Circle().trim(from: 0, to: CGFloat(min(1, m.progress/m.target))).stroke(app.tint, style: .init(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)); Image(systemName: m.symbol).font(.system(size: 14, weight: .bold)) }.frame(width: 40, height: 40)
        VStack(alignment: .leading, spacing: 3) { Text(m.title).font(.round(14, .semibold)).lineLimit(1); HStack(spacing: 5) { Text("\(Int(m.progress)) of \(Int(m.target))").foregroundStyle(.white.opacity(0.65)); CoinIcon(size: 14); Text("\(m.reward)") }.font(.round(12, .medium).monospacedDigit()) }
    }.foregroundStyle(.white).padding(.leading, 10).padding(.trailing, 18).frame(height: app.compact ? 56 : 62).glassEffect(.regular, in: .capsule) } }

struct WorldsView: View { @Environment(AppModel.self) var app; @Namespace private var ns
    var body: some View {
        let t = app.theme, open = app.save.worldOpen(t.id)
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.55), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            if app.compact { compact(t, open) } else {
            VStack(spacing: 0) {
                HStack { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.measured("back"); Spacer(); Wallet() }.padding(.top, 14).safe(app, bottom: false)
                Spacer(minLength: 12)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.name).font(.round(64, .black)).tracking(-1.5).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                        if !open { Label("Earn \(t.stars - app.save.totalStars) more stars to open this world", systemImage: "lock.fill").font(.round(16, .semibold)).padding(.horizontal, 18).frame(height: 44).glassEffect(.regular, in: .capsule).padding(.top, 8) }
                    }.foregroundStyle(.white).legible().id(t.id).arrive(.asymmetric(insertion: .push(from: .bottom), removal: .opacity)).frame(maxWidth: 480, alignment: .leading)
                    Spacer(minLength: 30)
                    GlassEffectContainer(spacing: 12) { VStack(spacing: 12) { ForEach(EventKind.events, id: \.rawValue) { EventCard(spec: EventSpec(world: t.id, kind: $0), selected: app.eventIndex == $0.rawValue) } } }.frame(width: 390).id("e\(t.id)").arrive(.asymmetric(insertion: .push(from: .trailing), removal: .opacity))
                }
                Spacer().frame(height: 28)
                thumbs(small: false)
            }.padding(24).padding(.horizontal, 14).safe(app, top: false)
            }
        }
    }
    private func thumbs(small: Bool) -> some View { let t = app.theme
        return HStack(spacing: small ? 8 : 14) { ForEach(Theme.all, id: \.id) { w in WorldThumb(t: w, selected: w.id == t.id, open: app.save.worldOpen(w.id), stars: EventKind.events.reduce(0) { $0 + app.save.stars(EventSpec(world: w.id, kind: $1)) }, small: small).onTapGesture { app.selectWorld(w.id) } } }.frame(height: small ? 74 : 124) }
    /// A phone: the worlds go under the name on the left, so the events can have the whole height on the right.
    private func compact(_ t: Theme, _ open: Bool) -> some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.measured("back")
                Spacer(minLength: 6)
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.name).font(.round(46, .black)).tracking(-1).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    if !open { Label("Earn \(t.stars - app.save.totalStars) more stars to open this world", systemImage: "lock.fill").font(.round(15, .semibold)).padding(.horizontal, 16).frame(height: 40).glassEffect(.regular, in: .capsule) }
                }.foregroundStyle(.white).legible().id(t.id).arrive(.asymmetric(insertion: .push(from: .bottom), removal: .opacity))
                thumbs(small: true).padding(.top, 6)
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 10) {
                Wallet()
                GlassEffectContainer(spacing: 10) { VStack(spacing: 10) { ForEach(EventKind.events, id: \.rawValue) { EventCard(spec: EventSpec(world: t.id, kind: $0), selected: app.eventIndex == $0.rawValue) } } }.frame(width: 372).id("e\(t.id)").arrive(.asymmetric(insertion: .push(from: .trailing), removal: .opacity))
                Spacer(minLength: 0)
            }
        }.padding(.horizontal, 18).padding(.vertical, 14).safe(app)
    } }
struct WorldThumb: View { let t: Theme, selected: Bool, open: Bool, stars: Int; var small = false; @State private var hover = false
    var body: some View {
        Art.image("world-\(t.id)").resizable().interpolation(.high).scaledToFill().frame(minWidth: 0, maxWidth: .infinity).frame(height: small ? (selected ? 72 : 60) : selected ? 120 : 98).saturation(open ? 1 : 0.15).brightness(open ? 0 : -0.15)
            .overlay(alignment: .bottomLeading) { HStack(spacing: 4) { Image(systemName: open ? "star.fill" : "lock.fill").foregroundStyle(open ? Color(hex: 0xFFD25E) : .white); Text(open ? "\(stars) of 9" : "\(t.stars)") }.font(.round(12).monospacedDigit()).foregroundStyle(.white).padding(.horizontal, small ? 7 : 10).frame(height: small ? 22 : 26).glassEffect(.regular, in: .capsule).padding(small ? 4 : 8) }
            .clipShape(.rect(cornerRadius: small ? 16 : 22)).overlay { RoundedRectangle(cornerRadius: small ? 16 : 22).strokeBorder(.white.opacity(selected ? 0.95 : 0.25), lineWidth: selected ? 3 : 1) }.shadow(color: .black.opacity(0.35), radius: selected ? 18 : 8, y: 6)
            .scaleEffect(hover && !selected ? 1.04 : 1).onHover { hover = $0 }.animation(.spring(duration: 0.4, bounce: 0.35), value: selected).animation(.spring(duration: 0.3), value: hover).accessibilityElement().accessibilityLabel(t.name).accessibilityAddTraits(.isButton)
    } }
struct EventCard: View { let spec: EventSpec, selected: Bool; @Environment(AppModel.self) var app; @State private var hover = false
    private var record: String? { if let t = app.save.bestTime[spec.id] { return timeText(t) }; if let c = app.save.bestCoins[spec.id] { return "\(c) coins" }; return nil }
    var body: some View {
        let open = app.save.open(spec), stars = app.save.stars(spec)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) { Image(systemName: open ? spec.kind.symbol : "lock.fill").font(.system(size: 20, weight: .bold)).frame(width: 28); VStack(alignment: .leading, spacing: 2) { Text(spec.kind.title).font(.round(19)); Text(open ? spec.summary : app.save.worldOpen(spec.world) ? "Earn a star in the event above" : "World locked").font(.round(13, .medium)).opacity(0.75) }; Spacer(); StarRow(filled: stars, size: 15) }
            if selected && open {
                HStack(spacing: 8) { ForEach(0..<3, id: \.self) { i in VStack(spacing: 5) { StarRowMini(n: i + 1, on: stars > i); Text(spec.goals[i]).font(.round(12, .semibold)).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity).padding(.vertical, 9).background(.white.opacity(stars > i ? 0.2 : 0.09), in: .rect(cornerRadius: 14)) } }
                HStack { if let record { Label(record, systemImage: "crown.fill").font(.round(14, .semibold).monospacedDigit()).foregroundStyle(Color(hex: 0xFFE08A)) }; Spacer(); Button { app.startEvent() } label: { HStack(spacing: 8) { Text("Start"); Image(systemName: "arrow.right") }.font(.round(16)).foregroundStyle(Color(hex: 0x2A1E44)).padding(.horizontal, 20).frame(height: app.compact ? 48 : 38).background(.white, in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight(dark: true)) }
            }
        }.foregroundStyle(.white).padding(.horizontal, app.compact ? 16 : 20).padding(.vertical, app.compact ? 11 : 15).opacity(open ? 1 : 0.6).background { RoundedRectangle(cornerRadius: 26).fill(app.tint.opacity(0.55)).opacity(selected ? 1 : 0) }.background { RoundedRectangle(cornerRadius: 26).fill(.white.opacity(0.14)).opacity(hover && !selected ? 1 : 0) }.clipShape(.rect(cornerRadius: 26)).contentShape(.rect(cornerRadius: 26)).onHover { hover = $0 }.animation(.easeOut(duration: 0.15), value: hover)
        .glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.3)), in: .rect(cornerRadius: 26)).modifier(Shake(n: CGFloat(app.refused), on: selected)).onTapGesture { selected ? app.startEvent() : app.selectEvent(spec.kind.rawValue) }
    } }
struct StarRowMini: View { let n: Int, on: Bool; var body: some View { HStack(spacing: 2) { ForEach(0..<n, id: \.self) { _ in Image(systemName: "star.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(on ? Color(hex: 0xFFD25E) : .white.opacity(0.5)) } } } }

struct GarageView: View { @Environment(AppModel.self) var app; @Namespace private var ns
    private var title: String { let i = app.picks[app.tab.rawValue]; switch app.tab { case .racers: return Racer.all[i].name; case .karts: return Chassis.all[i].name; case .paint: return Paint.all[i].name; case .trails: return Trail.all[i].name } }
    var body: some View { let c = app.compact
        ZStack {
            VStack { HStack { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.measured("back"); Spacer(); Wallet() }.padding(.top, c ? 0 : 14); Spacer() }.padding(c ? 16 : 24).padding(.horizontal, c ? 2 : 14).safe(app)
            // The panel stands on the right, centred in the height under the top bar; the kart turns on the left, clear of it and sharp
            HStack { Spacer()
                VStack(alignment: .leading, spacing: c ? 10 : 16) {
                    tabs
                    Text(title).font(.round(c ? 24 : 30, .black)).contentTransition(.opacity).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 4)
                    content.frame(height: c ? 150 : 196) // the tallest grid, the karts, so the panel keeps one size across tabs; shorter grids sit in the middle, with even space above and below
                    action
                }.foregroundStyle(.white).padding(c ? 14 : 20).frame(width: c ? 392 : 420).panel(c ? 30 : 34).measured("garage-panel")
            }.frame(maxHeight: .infinity).padding(.trailing, c ? 18 : 38).padding(.top, (c ? 16 : 38) + barHeight).safe(app, bottom: false) // centred between the top bar and the bottom edge: the same gap under the bar as under the panel
        }.opacity(app.unlock == nil ? 1 : 0).allowsHitTesting(app.unlock == nil)
    }
    /// Four even segments, each an icon over its name, the chosen one lit: big enough for a thumb, and nothing squeezed.
    private var tabs: some View {
        HStack(spacing: 4) { ForEach(GarageTab.allCases, id: \.rawValue) { t in let on = t == app.tab
            Button { app.setTab(t) } label: { VStack(spacing: 4) { Image(systemName: t.symbol).font(.system(size: 17, weight: .bold)).frame(height: 20); Text(t.title).font(.round(13)).lineLimit(1).fixedSize() }
                .foregroundStyle(.white.opacity(on ? 1 : 0.7)).frame(maxWidth: .infinity).frame(height: Device.phone ? 58 : 54)
                .background { if on { RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.2)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.25), lineWidth: 1) }.matchedGeometryEffect(id: "tab", in: ns) } }.contentShape(.rect(cornerRadius: 16)) }
            .buttonStyle(.plain).modifier(HoverLight()).help(t.title).accessibilityLabel(t.title).accessibilityAddTraits(on ? .isSelected : []) } }
            .padding(4).background(.white.opacity(0.08), in: .rect(cornerRadius: 20))
    }
    @ViewBuilder private var content: some View {
        let i = app.picks[app.tab.rawValue], k: CGFloat = app.compact ? 0.78 : 1 // a phone's tiles are a little smaller, so the panel fits under the wallet
        switch app.tab {
        case .racers: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 3), spacing: 12) { ForEach(Racer.all) { r in tile(r.id, owned: app.save.racers.contains(r.id)) { Portrait(id: r.id, size: 72*k, ring: i == r.id ? .white : nil) } } }
        case .karts: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 8), count: 4), spacing: 10) { ForEach(Chassis.all) { c in tile(c.id, owned: app.save.kartsOwned.contains(c.id)) { Art.image("kart-\(c.id)").resizable().interpolation(.high).scaledToFit().frame(width: 84*k, height: 84*k).background(.white.opacity(i == c.id ? 0.24 : 0.1), in: .rect(cornerRadius: 20)).overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white, lineWidth: i == c.id ? 4 : 0) } } } }
        case .paint: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 4), spacing: 16) { ForEach(Paint.all) { p in tile(p.id, owned: app.save.paints.contains(p.id)) { Circle().fill(AngularGradient(colors: p.metal > 0.5 ? [Color(hex: p.body), .white, Color(hex: p.body), Color(hex: p.body).mix(with: .black, by: 0.3), Color(hex: p.body)] : [Color(hex: p.body), Color(hex: p.body).mix(with: .white, by: 0.25), Color(hex: p.body)], center: .center)).overlay(alignment: .bottom) { Capsule().fill(Color(hex: p.accent)).frame(width: 26, height: 8).padding(.bottom, 10) }.frame(width: 62*k, height: 62*k).overlay { Circle().strokeBorder(.white, lineWidth: i == p.id ? 4 : 1).opacity(i == p.id ? 1 : 0.4) } } } }
        case .trails: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 3), spacing: 16) { ForEach(Trail.all) { t in tile(t.id, owned: app.save.trails.contains(t.id)) { Group { if t.symbol == "bow" { BowShape().frame(width: 38, height: 26).phaseAnimator(Motion.calm ? [1] : [1, 1.25, 1], trigger: i == t.id) { v, s in v.scaleEffect(s) } animation: { _ in .spring(duration: 0.25, bounce: 0.4) } } else { Image(systemName: t.symbol).font(.system(size: 30, weight: .bold)) } }.foregroundStyle(LinearGradient(colors: t.colors.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)).symbolEffect(.bounce, value: i == t.id).frame(width: 76*k, height: 76*k).background(.white.opacity(i == t.id ? 0.24 : 0.1), in: .circle).overlay { Circle().strokeBorder(.white, lineWidth: i == t.id ? 4 : 0) } } } }
        }
    }
    private func tile<V: View>(_ id: Int, owned: Bool, @ViewBuilder _ v: () -> V) -> some View { let on = app.picks[app.tab.rawValue] == id; return Button { app.pick(id) } label: { v().overlay(alignment: .bottomTrailing) { if !owned { Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold)).padding(6).background(Color(hex: 0x1C1638).opacity(0.85), in: .circle) } }.opacity(owned || on ? 1 : 0.72).scaleEffect(on ? 1.08 : 1).frame(maxWidth: .infinity).contentShape(.rect) }.buttonStyle(.plain).modifier(HoverLight()) }
    private var action: some View {
        let rich = app.sandbox || app.save.coins >= app.price // Sandbox unlocks for free
        return Button { app.confirmPick() } label: { HStack(spacing: 9) { if app.owned { Image(systemName: "checkmark"); Text("Equipped") } else if rich { Text("Unlock"); CoinIcon(size: 20); Text("\(app.price)").monospacedDigit() } else { Text("Need"); CoinIcon(size: 20); Text("\(app.price - app.save.coins) more").monospacedDigit() } }.font(.round(18)).foregroundStyle(app.owned ? .white : Color(hex: 0x2A1E44)).frame(maxWidth: .infinity).frame(height: tap(52)).background(app.owned ? AnyShapeStyle(.white.opacity(0.14)) : AnyShapeStyle(.white.opacity(rich ? 1 : 0.5)), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight(dark: true)).disabled(app.owned).modifier(Shake(n: CGFloat(app.short)))
    } }

struct PauseView: View { @Environment(AppModel.self) var app
    var body: some View { ZStack { Color(hex: 0x140F2C).opacity(0.45)
        if app.sandbox { HStack { Spacer(); SandboxTools() }.padding(.trailing, app.compact ? 18 : 38).safe(app) }
        VStack(spacing: app.compact ? 16 : 24) { Text("Paused").font(.round(app.compact ? 46 : 56, .black)).foregroundStyle(.white).legible()
            GlassEffectContainer(spacing: 12) { VStack(spacing: 12) { ForEach(Array([("Resume","play.fill"),("Restart","arrow.counterclockwise"),("Settings","slider.horizontal.3"),("Leave race","door.left.hand.open")].enumerated()), id: \.offset) { i, b in MenuButton(title: b.0, symbol: b.1, selected: app.focusShown && app.pauseIndex == i, tint: app.tint, width: 290, point: { app.point(pause: i) }) { app.pauseAction(i) } } } }
            if app.touchActive && app.touchPrefs.tilt { Button { app.recentre() } label: { Label("Recentre steering and resume", systemImage: "steeringwheel").font(.round(15)).padding(.horizontal, 20).frame(height: tap(46)).contentShape(.capsule) }.buttonStyle(.plain).foregroundStyle(.white).glassEffect(.regular.interactive(), in: .capsule) }
            ControlsHint(showMute: true) }.measured("pause-menu") }.ignoresSafeArea() } }
struct ControlsHint: View { var showMute = false; @Environment(AppModel.self) var app
    var body: some View { HStack(spacing: 22) { if app.touchActive { item([.steer], app.touchPrefs.tilt ? "Turn to steer" : app.touchPrefs.leftHanded ? "Steer with your right thumb" : "Steer with your left thumb"); item([.drift], "Hold to drift, tap in the air for a trick"); item([.boost], "Boost"); item([.brake], "Brake") } else {
        if app.padActive { item([.steer], "Steer"); item([.drive], "Accelerate"); item([.brake], "Brake") } else { item([.steer, .drive, .brake], "Drive") }; item([.drift], "Drift, or trick in the air"); item([.boost], "Boost"); if showMute && !app.padActive { item([.mute], app.muted ? "Unmute" : "Mute") } } }.font(.round(14, .semibold)).foregroundStyle(.white).padding(.horizontal, 22).frame(height: 50).glassEffect(.regular, in: .capsule) }
    private func item(_ k: [Hint.Act], _ t: String) -> some View { HStack(spacing: 5) { ForEach(k, id: \.self) { Hint($0) }; Text(t).padding(.leading, 4) }.fixedSize() } }

/// A sheet of drawing paper laid over the world: fine fibres and a warm tooth, tiled. Drawn once.
struct Paper: View {
    static var grainImage: NSImage { grain }
    private static let grain: NSImage = {
        let n = 384; var rng = SystemRandomNumberGenerator()
        let img = drawImage(n, n) { c in
            for _ in 0..<5200 { let x = CGFloat.random(in: 0..<CGFloat(n), using: &rng), y = CGFloat.random(in: 0..<CGFloat(n), using: &rng), r = CGFloat.random(in: 0.6...1.6, using: &rng), dark = Bool.random(using: &rng)
                c.setFillColor(dark ? CGColor(srgbRed: 0.42, green: 0.3, blue: 0.2, alpha: CGFloat.random(in: 0.05...0.13, using: &rng)) : CGColor(srgbRed: 1, green: 0.97, blue: 0.9, alpha: CGFloat.random(in: 0.08...0.2, using: &rng)))
                for dx in [-n, 0, n] { for dy in [-n, 0, n] { c.fillEllipse(in: CGRect(x: x + CGFloat(dx) - r, y: y + CGFloat(dy) - r, width: r*2, height: r*2)) } } }
            c.setLineCap(.round)
            for _ in 0..<420 { let x = CGFloat.random(in: 0..<CGFloat(n), using: &rng), y = CGFloat.random(in: 0..<CGFloat(n), using: &rng), a = CGFloat.random(in: 0..<(.pi), using: &rng), l = CGFloat.random(in: 4...14, using: &rng)
                c.setStrokeColor(CGColor(srgbRed: 0.45, green: 0.33, blue: 0.22, alpha: CGFloat.random(in: 0.05...0.11, using: &rng))); c.setLineWidth(CGFloat.random(in: 0.5...1, using: &rng))
                for dx in [-n, 0, n] { for dy in [-n, 0, n] { c.move(to: CGPoint(x: x + CGFloat(dx), y: y + CGFloat(dy))); c.addLine(to: CGPoint(x: x + CGFloat(dx) + cos(a)*l, y: y + CGFloat(dy) + sin(a)*l)); c.strokePath() } } }
        }
        return NSImage(cgImage: img, size: NSSize(width: n, height: n))
    }()
    var body: some View { ZStack { Color(hex: 0xF5E6CC).opacity(0.1); Image(nsImage: Paper.grain).resizable(resizingMode: .tile) } }
}
