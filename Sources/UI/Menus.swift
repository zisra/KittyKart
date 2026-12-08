import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) var app
    var body: some View {
        ZStack {
            switch app.screen {
            case .home: HomeView().transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            case .worlds: WorldsView().transition(.opacity.combined(with: .scale(scale: 1.04)))
            case .garage: GarageView().transition(.move(edge: .trailing).combined(with: .opacity))
            case .race: RaceView().transition(.opacity)
            case .results: if let o = app.outcome { ResultsView(o: o).transition(.move(edge: .trailing).combined(with: .opacity)) }
            }
            if app.paused { PauseView().transition(.opacity) }
            if app.settings { SettingsView().transition(.opacity.combined(with: .scale(scale: 0.94))) }
            Curtain(closed: app.curtain)
        }
        .environment(\.colorScheme, .dark).frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
    }
}

/// An iris that closes between scenes.
struct Iris: Shape { var open: CGFloat; var animatableData: CGFloat { get { open } set { open = newValue } }
    func path(in r: CGRect) -> Path { var p = Path(r); let q = hypot(r.width, r.height)*0.52*max(0, open); p.addEllipse(in: CGRect(x: r.midX - q, y: r.midY - q, width: q*2, height: q*2)); return p } }
struct Curtain: View { let closed: Bool; @Environment(AppModel.self) var app
    var body: some View { ZStack {
        Iris(open: closed ? 0 : 1).fill(LinearGradient(colors: [app.tint, app.tint2], startPoint: .topLeading, endPoint: .bottomTrailing), style: FillStyle(eoFill: true))
        VStack(spacing: 16) { Image(systemName: "pawprint.fill").font(.system(size: 76, weight: .black)).symbolEffect(.breathe, isActive: closed); Text(app.theme.name).font(.round(26)) }.foregroundStyle(.white).opacity(closed ? 1 : 0).scaleEffect(closed ? 1 : 1.5)
    }.allowsHitTesting(closed).accessibilityHidden(!closed).ignoresSafeArea() } }

struct HomeView: View { @Environment(AppModel.self) var app
    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.62), location: 0), .init(color: .clear, location: 0.55)], startPoint: .leading, endPoint: .trailing).allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                VStack(alignment: .leading, spacing: -18) { Text("Kitten"); Text("Kart").padding(.leading, 46) }.font(.round(104, .black)).tracking(-3).foregroundStyle(LinearGradient(colors: [.white, Color(hex: 0xFFE3EE)], startPoint: .top, endPoint: .bottom)).shadow(color: app.tint.opacity(0.9), radius: 0, y: 5).legible().accessibilityElement(children: .combine)
                Spacer().frame(height: 34)
                GlassEffectContainer(spacing: 12) { VStack(alignment: .leading, spacing: 12) {
                    MenuButton(title: "Race", symbol: "flag.checkered", selected: app.homeIndex == 0, tint: app.tint) { app.homeAction(0) }
                    MenuButton(title: "Garage", symbol: "wrench.and.screwdriver.fill", selected: app.homeIndex == 1, tint: app.tint) { app.homeAction(1) }
                    MenuButton(title: "Settings", symbol: "slider.horizontal.3", selected: app.homeIndex == 2, tint: app.tint) { app.homeAction(2) }
                } }
                Spacer()
                VStack(alignment: .leading, spacing: 12) { Text("Missions").font(.round(15, .semibold)).foregroundStyle(.white.opacity(0.8)).legible()
                    GlassEffectContainer(spacing: 12) { HStack(spacing: 12) { ForEach(app.save.missions) { MissionCard(m: $0) } } } }
            }.padding(.horizontal, 54).padding(.bottom, 38).padding(.top, 40).frame(maxWidth: .infinity, alignment: .leading)
            VStack { HStack { Spacer(); Wallet() }; Spacer() }.padding(24)
        }
    } }
struct MissionCard: View { let m: Mission; @Environment(AppModel.self) var app
    var body: some View { HStack(spacing: 12) {
        ZStack { Circle().stroke(.white.opacity(0.18), lineWidth: 4); Circle().trim(from: 0, to: CGFloat(min(1, m.progress/m.target))).stroke(app.tint, style: .init(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)); Image(systemName: m.symbol).font(.system(size: 14, weight: .bold)) }.frame(width: 40, height: 40)
        VStack(alignment: .leading, spacing: 3) { Text(m.title).font(.round(14, .semibold)).lineLimit(1); HStack(spacing: 5) { Text("\(Int(m.progress)) of \(Int(m.target))").foregroundStyle(.white.opacity(0.65)); CoinIcon(size: 14); Text("\(m.reward)") }.font(.round(12, .medium).monospacedDigit()) }
    }.foregroundStyle(.white).padding(.leading, 10).padding(.trailing, 18).frame(height: 62).glassEffect(.regular, in: .capsule) } }

struct WorldsView: View { @Environment(AppModel.self) var app; @Namespace private var ns
    var body: some View {
        let t = app.theme, open = app.save.worldOpen(t.id)
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.55), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.padding(.top, 14); Spacer(); Wallet() }
                Spacer(minLength: 12)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.name).font(.round(64, .black)).tracking(-1.5).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true); Text(t.tagline).font(.round(20, .medium)).opacity(0.92)
                        if !open { Label("Earn \(t.stars - app.save.totalStars) more stars to open this world", systemImage: "lock.fill").font(.round(16, .semibold)).padding(.horizontal, 18).frame(height: 44).glassEffect(.regular, in: .capsule).padding(.top, 8) }
                    }.foregroundStyle(.white).legible().id(t.id).transition(.asymmetric(insertion: .push(from: .bottom), removal: .opacity)).frame(maxWidth: 480, alignment: .leading)
                    Spacer(minLength: 30)
                    GlassEffectContainer(spacing: 12) { VStack(spacing: 12) { ForEach(EventKind.allCases, id: \.rawValue) { EventCard(spec: EventSpec(world: t.id, kind: $0), selected: app.eventIndex == $0.rawValue) } } }.frame(width: 390).id("e\(t.id)").transition(.asymmetric(insertion: .push(from: .trailing), removal: .opacity))
                }
                Spacer().frame(height: 28)
                HStack(spacing: 14) { ForEach(Theme.all, id: \.id) { w in WorldThumb(t: w, selected: w.id == t.id, open: app.save.worldOpen(w.id), stars: EventKind.allCases.reduce(0) { $0 + app.save.stars(EventSpec(world: w.id, kind: $1)) }).onTapGesture { app.selectWorld(w.id) } } }.frame(height: 124)
            }.padding(24).padding(.horizontal, 14)
        }
    } }
struct WorldThumb: View { let t: Theme, selected: Bool, open: Bool, stars: Int; @State private var hover = false
    var body: some View {
        Art.image("world-\(t.id)").resizable().interpolation(.high).scaledToFill().frame(minWidth: 0, maxWidth: .infinity).frame(height: selected ? 120 : 98).saturation(open ? 1 : 0.15).brightness(open ? 0 : -0.15)
            .overlay(alignment: .bottomLeading) { HStack(spacing: 4) { Image(systemName: open ? "star.fill" : "lock.fill").foregroundStyle(open ? Color(hex: 0xFFD25E) : .white); Text(open ? "\(stars) of 9" : "\(t.stars)") }.font(.round(12).monospacedDigit()).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 26).glassEffect(.regular, in: .capsule).padding(8) }
            .clipShape(.rect(cornerRadius: 22)).overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(selected ? 0.95 : 0.25), lineWidth: selected ? 3 : 1) }.shadow(color: .black.opacity(0.35), radius: selected ? 18 : 8, y: 6)
            .scaleEffect(hover && !selected ? 1.04 : 1).onHover { hover = $0 }.animation(.spring(duration: 0.4, bounce: 0.35), value: selected).animation(.spring(duration: 0.3), value: hover).accessibilityElement().accessibilityLabel(t.name).accessibilityAddTraits(.isButton)
    } }
struct EventCard: View { let spec: EventSpec, selected: Bool; @Environment(AppModel.self) var app
    private var record: String? { if let t = app.save.bestTime[spec.id] { return timeText(t) }; if let c = app.save.bestCoins[spec.id] { return "\(c) coins" }; return nil }
    var body: some View {
        let open = app.save.open(spec), stars = app.save.stars(spec)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) { Image(systemName: open ? spec.kind.symbol : "lock.fill").font(.system(size: 20, weight: .bold)).frame(width: 28); VStack(alignment: .leading, spacing: 2) { Text(spec.kind.title).font(.round(19)); Text(open ? spec.summary : app.save.worldOpen(spec.world) ? "Earn a star in the event above" : "World locked").font(.round(13, .medium)).opacity(0.75) }; Spacer(); StarRow(filled: stars, size: 15) }
            if selected && open {
                HStack(spacing: 8) { ForEach(0..<3, id: \.self) { i in VStack(spacing: 5) { StarRowMini(n: i + 1, on: stars > i); Text(spec.goals[i]).font(.round(12, .semibold)).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity).padding(.vertical, 9).background(.white.opacity(stars > i ? 0.2 : 0.09), in: .rect(cornerRadius: 14)) } }
                HStack { if let record { Label(record, systemImage: "crown.fill").font(.round(14, .semibold).monospacedDigit()).foregroundStyle(Color(hex: 0xFFE08A)) }; Spacer(); Button { app.startEvent() } label: { HStack(spacing: 8) { Text("Start"); Image(systemName: "arrow.right") }.font(.round(16)).foregroundStyle(Color(hex: 0x2A1E44)).padding(.horizontal, 20).frame(height: 38).background(.white, in: .capsule) }.buttonStyle(.plain) }
            }
        }.foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 15).opacity(open ? 1 : 0.6).contentShape(.rect(cornerRadius: 26))
        .glassEffect(selected ? .regular.tint(app.tint.opacity(0.6)).interactive() : .regular.tint(Color(hex: 0x1C1638).opacity(0.3)).interactive(), in: .rect(cornerRadius: 26)).modifier(Shake(n: selected ? CGFloat(app.refused) : 0)).onTapGesture { selected ? app.startEvent() : app.selectEvent(spec.kind.rawValue) }
    } }
struct StarRowMini: View { let n: Int, on: Bool; var body: some View { HStack(spacing: 2) { ForEach(0..<n, id: \.self) { _ in Image(systemName: "star.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(on ? Color(hex: 0xFFD25E) : .white.opacity(0.5)) } } } }

struct GarageView: View { @Environment(AppModel.self) var app; @Namespace private var ns
    private var title: String { let i = app.picks[app.tab.rawValue]; switch app.tab { case .racers: return Racer.all[i].name; case .paint: return Paint.all[i].name; case .trails: return Trail.all[i].name; case .upgrades: return Upgrade.all[i].name } }
    private var detail: String { let i = app.picks[app.tab.rawValue]; switch app.tab { case .racers: return Racer.all[i].blurb; case .paint: return Paint.all[i].metal > 0.5 ? "Metallic finish" : "Glossy finish"; case .trails: return "Streams behind you when you boost"; case .upgrades: return Upgrade.all[i].detail } }
    var body: some View {
        ZStack {
            VStack { HStack(alignment: .top) { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.padding(.top, 14); Spacer(); Wallet() }; Spacer() }.padding(24).padding(.horizontal, 14)
            HStack { Spacer()
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 4) { ForEach(GarageTab.allCases, id: \.rawValue) { t in Button { app.setTab(t) } label: { HStack(spacing: 6) { Image(systemName: t.symbol).font(.system(size: 13, weight: .bold)); if t == app.tab { Text(t.title).font(.round(14)).fixedSize() } }.foregroundStyle(.white).frame(maxWidth: t == app.tab ? .infinity : 52).frame(height: 40).background { if t == app.tab { Capsule().fill(app.tint.opacity(0.85)).matchedGeometryEffect(id: "tab", in: ns) } }.contentShape(.capsule) }.buttonStyle(.plain).help(t.title).accessibilityLabel(t.title) } }.padding(4).background(.white.opacity(0.1), in: .capsule)
                    VStack(alignment: .leading, spacing: 5) { Text(title).font(.round(32, .black)).contentTransition(.opacity); Text(detail).font(.round(15, .medium)).opacity(0.8).fixedSize(horizontal: false, vertical: true) }.frame(minHeight: 82, alignment: .topLeading)
                    content.frame(height: 318, alignment: .top)
                    action
                }.foregroundStyle(.white).padding(24).frame(width: 420).panel(34)
            }.padding(.trailing, 38).padding(.top, 62)
        }
    }
    @ViewBuilder private var content: some View {
        let i = app.picks[app.tab.rawValue]
        switch app.tab {
        case .racers: VStack(spacing: 16) { LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 3), spacing: 12) { ForEach(Racer.all) { r in tile(r.id, owned: app.save.racers.contains(r.id)) { Portrait(id: r.id, size: 72, ring: i == r.id ? .white : nil) } } }; let r = Racer.all[i]; VStack(spacing: 9) { stat("Speed", (r.speed - 0.94)/0.11); stat("Pick-up", (r.accel - 0.6)/0.78); stat("Handling", (r.handling - 0.85)/0.32) } }
        case .paint: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 4), spacing: 16) { ForEach(Paint.all) { p in tile(p.id, owned: app.save.paints.contains(p.id)) { Circle().fill(AngularGradient(colors: p.metal > 0.5 ? [Color(hex: p.body), .white, Color(hex: p.body), Color(hex: p.body).mix(with: .black, by: 0.3), Color(hex: p.body)] : [Color(hex: p.body), Color(hex: p.body).mix(with: .white, by: 0.25), Color(hex: p.body)], center: .center)).overlay(alignment: .bottom) { Capsule().fill(Color(hex: p.accent)).frame(width: 26, height: 8).padding(.bottom, 10) }.frame(width: 62, height: 62).overlay { Circle().strokeBorder(.white, lineWidth: i == p.id ? 4 : 1).opacity(i == p.id ? 1 : 0.4) } } } }
        case .trails: LazyVGrid(columns: Array(repeating: .init(.flexible(), spacing: 10), count: 3), spacing: 16) { ForEach(Trail.all) { t in tile(t.id, owned: app.save.trails.contains(t.id)) { Image(systemName: t.symbol).font(.system(size: 30, weight: .bold)).foregroundStyle(LinearGradient(colors: t.colors.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)).symbolEffect(.bounce, value: i == t.id).frame(width: 76, height: 76).background(.white.opacity(i == t.id ? 0.24 : 0.1), in: .circle).overlay { Circle().strokeBorder(.white, lineWidth: i == t.id ? 4 : 0) } } } }
        case .upgrades: VStack(spacing: 12) { ForEach(0..<3, id: \.self) { k in Button { app.pick(k) } label: { HStack(spacing: 14) { Image(systemName: Upgrade.all[k].symbol).font(.system(size: 20, weight: .bold)).frame(width: 30); VStack(alignment: .leading, spacing: 8) { Text(Upgrade.all[k].name).font(.round(17)); HStack(spacing: 5) { ForEach(0..<5, id: \.self) { n in Capsule().fill(n < app.save.upgrades[k] ? AnyShapeStyle(app.tint2) : AnyShapeStyle(.white.opacity(0.18))).frame(height: 7) } } }; Text("\(app.save.upgrades[k]) / 5").font(.round(14).monospacedDigit()).opacity(0.75) }.padding(16).background(.white.opacity(i == k ? 0.2 : 0.07), in: .rect(cornerRadius: 22)).overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(i == k ? 0.8 : 0), lineWidth: 2) }.contentShape(.rect) }.buttonStyle(.plain) } }
        }
    }
    private func tile<V: View>(_ id: Int, owned: Bool, @ViewBuilder _ v: () -> V) -> some View { let on = app.picks[app.tab.rawValue] == id; return Button { app.pick(id) } label: { v().overlay(alignment: .bottomTrailing) { if !owned { Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold)).padding(6).background(Color(hex: 0x1C1638).opacity(0.85), in: .circle) } }.opacity(owned || on ? 1 : 0.72).scaleEffect(on ? 1.08 : 1).frame(maxWidth: .infinity) }.buttonStyle(.plain) }
    private func stat(_ n: String, _ v: Float) -> some View { HStack(spacing: 12) { Text(n).font(.round(13, .semibold)).frame(width: 66, alignment: .leading).opacity(0.85); GeometryReader { g in Capsule().fill(.white.opacity(0.14)).overlay(alignment: .leading) { Capsule().fill(LinearGradient(colors: [app.tint, app.tint2], startPoint: .leading, endPoint: .trailing)).frame(width: g.size.width*CGFloat(clamp(v, 0.08, 1))) } }.frame(height: 8) } }
    private var action: some View {
        let max = app.tab == .upgrades && app.owned, rich = app.save.coins >= app.price
        return Button { app.confirmPick() } label: { HStack(spacing: 9) { if max { Text("Fully upgraded") } else if app.owned { Image(systemName: "checkmark"); Text("Equipped") } else { Text(app.tab == .upgrades ? "Upgrade" : "Unlock"); CoinIcon(size: 20); Text("\(app.price)").monospacedDigit() } }.font(.round(18)).foregroundStyle(app.owned ? .white : Color(hex: 0x2A1E44)).frame(maxWidth: .infinity).frame(height: 52).background(app.owned ? AnyShapeStyle(.white.opacity(0.14)) : AnyShapeStyle(.white.opacity(rich ? 1 : 0.5)), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).disabled(app.owned).modifier(Shake(n: CGFloat(app.refused)))
    } }

struct PauseView: View { @Environment(AppModel.self) var app
    var body: some View { ZStack { Color(hex: 0x140F2C).opacity(0.45)
        VStack(spacing: 24) { Text("Cat nap").font(.round(56, .black)).foregroundStyle(.white).legible()
            GlassEffectContainer(spacing: 12) { VStack(spacing: 12) { ForEach(Array([("Resume","play.fill"),("Restart","arrow.counterclockwise"),("Settings","slider.horizontal.3"),("Leave race","door.left.hand.open")].enumerated()), id: \.offset) { i, b in MenuButton(title: b.0, symbol: b.1, selected: app.pauseIndex == i, tint: app.tint, width: 290) { app.pauseAction(i) } } } }
            ControlsHint() } }.ignoresSafeArea() } }
struct ControlsHint: View { var body: some View { HStack(spacing: 22) { item(["←","→","↑","↓"], "Drive"); item(["shift"], "Drift, or trick in the air"); item(["space"], "Boost") }.font(.round(14, .semibold)).foregroundStyle(.white).padding(.horizontal, 22).frame(height: 50).glassEffect(.regular, in: .capsule) }
    private func item(_ k: [String], _ t: String) -> some View { HStack(spacing: 5) { ForEach(k, id: \.self) { Keycap($0) }; Text(t).padding(.leading, 4) }.fixedSize() } }

struct SettingsView: View { @Environment(AppModel.self) var app
    var body: some View { @Bindable var app = app
        ZStack { Color(hex: 0x140F2C).opacity(0.4).onTapGesture { app.setSettings(false) }
            VStack(alignment: .leading, spacing: 22) { HStack { Text("Settings").font(.round(30, .black)); Spacer(); IconButton(symbol: "xmark", label: "Close") { app.setSettings(false) } }
                row("Music", "music.note", $app.save.music); row("Effects", "speaker.wave.2.fill", $app.save.effects)
                Toggle(isOn: $app.save.smooth) { Label { VStack(alignment: .leading, spacing: 2) { Text("120 frames a second"); Text("Smoother on ProMotion displays, uses more battery").font(.round(12, .medium)).opacity(0.7) } } icon: { Image(systemName: "gauge.with.dots.needle.67percent").frame(width: 26) } }.toggleStyle(.switch).tint(app.tint).onChange(of: app.save.smooth) { app.frameRateChanged() }
            }.font(.round(16, .semibold)).foregroundStyle(.white).padding(28).frame(width: 460).panel(34).onChange(of: app.save.music) { app.volumesChanged() }.onChange(of: app.save.effects) { app.volumesChanged() } }.ignoresSafeArea() }
    private func row(_ t: String, _ s: String, _ v: Binding<Double>) -> some View { HStack { Label { Text(t) } icon: { Image(systemName: s).frame(width: 26) }.frame(width: 120, alignment: .leading); Slider(value: v).tint(app.tint) } } }
