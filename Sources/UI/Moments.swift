import SwiftUI

/// Something worth stopping for: a racer or kart just bought, or a world that has opened.
struct Unlock: Equatable { enum Kind { case racer, kart, world }; let kind: Kind, id: Int
    var label: String { switch kind { case .racer: "New racer"; case .kart: "New kart"; case .world: "New world" } }
    var name: String { switch kind { case .racer: Racer.all[id].name; case .kart: Chassis.all[id].name; case .world: Theme.all[id].name } }
    var detail: String { switch kind { case .racer: Racer.all[id].blurb; case .kart: Chassis.all[id].blurb; case .world: "Open with \(Theme.all[id].stars) stars. It has three new events." } } }

/// A single burst of confetti that flies out and falls.
struct Burst: View { let colors: [Color]; @State private var start = Date()
    var body: some View { TimelineView(.animation) { time in Canvas { c, size in
        let t = time.date.timeIntervalSince(start); guard t < 4 else { return }; var r = SeededRNG(11)
        for k in 0..<90 { let a = Double.random(in: 0...(2 * .pi), using: &r), v = Double.random(in: 260...860, using: &r), spin = Double.random(in: 2...9, using: &r), drag = (1 - exp(-t*1.9))/1.9
            let x = size.width/2 + cos(a)*v*drag, y = size.height*0.44 + sin(a)*v*drag*0.8 - 120*drag + 150*t*t; var q = c; q.translateBy(x: x, y: y); q.rotate(by: .radians(t*spin + a)); q.scaleBy(x: 1, y: abs(cos(t*spin*0.8 + a)) + 0.15); q.opacity = max(0, min(1, (3.6 - t)/0.9))
            q.fill(Path(roundedRect: CGRect(x: -6, y: -9, width: 12, height: 18), cornerRadius: 3), with: .color(colors[k % colors.count])) } } }.allowsHitTesting(false).accessibilityHidden(true) } }

struct UnlockView: View { let u: Unlock; @Environment(AppModel.self) var app; @Environment(\.calm) var calm; @State private var open = false
    var body: some View { u.kind == .world ? AnyView(world) : AnyView(garage) }
    private var garage: some View { // the kart itself is the show; this only names it
        HStack { VStack(alignment: .leading, spacing: 8) { Spacer(); Text(u.label).font(.round(20, .semibold)).opacity(0.9); Text(u.name).font(.round(68, .black)).minimumScaleFactor(0.6).lineLimit(1); Text(u.detail).font(.round(18, .medium)).opacity(0.9) }.foregroundStyle(.white).legible().offset(y: open || calm ? 0 : 40).opacity(open ? 1 : 0); Spacer() }.padding(54).contentShape(.rect).onTapGesture { app.dismissUnlock() }
            .accessibilityElement(children: .combine).onAppear { withAnimation(Motion.of(.spring(duration: 0.6, bounce: 0.3))) { open = true } } }
    private var world: some View { let t = Theme.all[u.id], a = Color(hex: t.accent), b = Color(hex: t.accent2)
        return ZStack { Color(hex: 0x140F2C).opacity(0.78)
            RadialGradient(colors: [a.opacity(0.55), .clear], center: .center, startRadius: 60, endRadius: 620).opacity(open ? 1 : 0)
            if !calm { Burst(colors: [a, b, .white, Color(hex: 0xFFD25E)]) }
            VStack(spacing: 20) {
                Text(u.label).font(.round(20, .semibold)).foregroundStyle(.white.opacity(0.85))
                Art.image("world-\(u.id)").resizable().interpolation(.high).scaledToFill().frame(width: app.compact ? 460 : 600, height: app.compact ? 230 : 320).mask { Circle().frame(width: 720, height: 720).scaleEffect(open || calm ? 1 : 0.02) }.clipShape(.rect(cornerRadius: 30)).overlay { RoundedRectangle(cornerRadius: 30).strokeBorder(.white.opacity(0.85), lineWidth: 4).opacity(open ? 1 : 0) }.shadow(color: a.opacity(0.6), radius: 40).opacity(open || !calm ? 1 : 0)
                VStack(spacing: 6) { Text(u.name).font(.round(app.compact ? 42 : 54, .black)); Text(u.detail).font(.round(17, .medium)).opacity(0.85) }.foregroundStyle(.white).scaleEffect(open || calm ? 1 : 0.7).opacity(open ? 1 : 0)
                HStack(spacing: 12) {
                    Button { app.dismissUnlock() } label: { HStack(spacing: 8) { Text("Later"); Hint(.back) }.font(.round(17)).foregroundStyle(.white).padding(.leading, 22).padding(.trailing, 14).frame(height: tap(52)).background(.white.opacity(0.16), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight())
                    Button { app.visit(u.id) } label: { HStack(spacing: 8) { Text("Go there"); Image(systemName: "arrow.right"); if app.focusShown { Hint(.confirm, ink: Color(hex: 0x2A1E44)) } }.font(.round(17)).foregroundStyle(Color(hex: 0x2A1E44)).padding(.horizontal, 28).frame(height: tap(52)).background(.white, in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight(dark: true))
                }.opacity(open ? 1 : 0).padding(.top, 4)
            }.measured("unlock-card")
        }.contentShape(.rect).ignoresSafeArea().onAppear { withAnimation(Motion.of(.spring(duration: 0.9, bounce: 0.2))) { open = true } } }
}

/// The key or controller button for something, whichever the player is using.
struct Hint: View { enum Act { case drive, brake, steer, drift, boost, pause, mute, confirm, back, skip, restart, prev, next, look }
    let act: Act; var size: CGFloat = 1, ink = Color.white; init(_ a: Act, size: CGFloat = 1, ink: Color = .white) { act = a; self.size = size; self.ink = ink }   // ink: dark on a white button
    @Environment(AppModel.self) var app
    private var keys: [String] { switch act { case .drive: ["↑"]; case .brake: ["↓"]; case .steer: ["←","→"]; case .drift: ["shift"]; case .boost: ["space"]; case .pause, .back: ["esc"]; case .mute: ["M"]; case .confirm, .skip: ["return"]; case .restart: ["R"]; case .prev: ["Q"]; case .next: ["E"]; case .look: ["C"] } }
    var body: some View { Group { if let s = app.padSymbol(act) { Image(systemName: s).font(.system(size: 20, weight: .semibold)) }
        else if app.touchActive { if let s = touch { Image(systemName: s).font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).frame(width: 28, height: 28).background(.white.opacity(0.18), in: .circle).overlay { Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1) } } } // the touch controls' own pictures; buttons on screen need no hint
        else { HStack(spacing: 5) { ForEach(keys, id: \.self) { Keycap($0, ink: ink) } } } }.scaleEffect(size).fixedSize() }
    /// The picture on the touch control that does this, as drawn in the race.
    private var touch: String? { switch act { case .drive: "arrow.up"; case .brake: "chevron.down"; case .steer: "arrow.left.and.right"; case .drift: "sparkles"; case .boost: "flame.fill"; default: nil } } }
extension LessonCard {
    /// The lesson in the touch controls' words: the kart drives itself, the left thumb steers, and drift and boost are buttons.
    var touchTitle: String { ["Off you go", "Hold Drift while turning", "Now let go", "Hold Boost", "Tap Drift in the air for a trick", "That's everything"][step.rawValue] }
    var touchDetail: String { step == .drive ? "Your kart drives itself. Slide your left thumb to steer." : detail }
}

struct LessonView: View { let card: LessonCard; @Environment(AppModel.self) var app
    private var act: Hint.Act? { switch card.step { case .drive: .drive; case .drift, .letGo, .trick: .drift; case .boost: .boost; case .done: nil } }
    var body: some View {
        HStack(spacing: 18) {
            ZStack { Circle().stroke(.white.opacity(0.18), lineWidth: 5); Circle().trim(from: 0, to: CGFloat(card.progress)).stroke(app.tint2, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).animation(.linear(duration: 0.1), value: card.progress)
                if let act { Hint(act) } else { Image(systemName: "checkmark").font(.system(size: 24, weight: .black)) } }.frame(width: 66, height: 66)
            VStack(alignment: .leading, spacing: 4) { Text(app.touchActive ? card.touchTitle : card.title).font(.round(21)); Text(app.touchActive ? card.touchDetail : card.detail).font(.round(14, .medium)).opacity(0.85).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) { ForEach(0..<4, id: \.self) { i in Capsule().fill(i < card.number ? AnyShapeStyle(app.tint2) : AnyShapeStyle(.white.opacity(i == card.number ? 0.6 : 0.2))).frame(width: 22, height: 4) } }.padding(.top, 4) }.frame(width: 300, alignment: .leading).id(card.step).transition(.opacity)
            if card.step != .done { Button { app.skipLesson() } label: { HStack(spacing: 8) { Text("Skip").font(.round(14)); Hint(.skip) }.padding(.horizontal, app.compact ? 18 : 12).frame(height: tap(40)).background(.white.opacity(0.14), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight()) }
        }.foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 14).glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.4)), in: .rect(cornerRadius: 34)).accessibilityElement(children: .contain)
    } }
