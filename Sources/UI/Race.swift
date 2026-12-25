import SwiftUI

struct RaceView: View { @Environment(AppModel.self) var app
    var body: some View {
        let h = app.hud, kind = app.racing.kind, field = kind == .race || (kind == .free && h.field > 1), touch = app.touchActive, c = app.compact
        ZStack {
            RadialGradient(colors: [.clear, TankRing.color.opacity(0.26)], center: .center, startRadius: 320, endRadius: 900).opacity(h.boosting ? 1 : 0).allowsHitTesting(false)
            // A charged drift glows at the screen's edges in its sparks' colour, blue and then pink, so the charge reads at a glance. Only while charged: nothing to draw otherwise
            ZStack { if h.driftLevel >= 2 { let pink = h.driftLevel == 3; RadialGradient(colors: [.clear, Color(hex: pink ? 0xFF5FB8 : 0x3FE0FF).opacity(pink ? 0.42 : 0.3)], center: .center, startRadius: 330, endRadius: 820).allowsHitTesting(false).accessibilityHidden(true).transition(.opacity).id(pink) } }.animation(Motion.of(.easeOut(duration: 0.25)), value: h.driftLevel)
            RadialGradient(colors: [.clear, Color(hex: 0xFF3A5E).opacity(0.75)], center: .center, startRadius: 200, endRadius: 800).opacity(app.hit ? 1 : 0).allowsHitTesting(false)
            // With touch controls the thumbs have the bottom corners, so the map goes up under the time, and the boost and drift buttons carry the tank and the charge
            // On iPhone and iPad the place says enough; the Mac also shows the whole field as a column of faces down the left side
            // With a finger, Pause has the top corner to itself, always there, as there's no Esc; with a mouse it shows when the pointer moves
            VStack { HStack(alignment: .top) { if field { PlaceBadge().padding(.top, c ? 2 : 14) }; Spacer()
                    // A running power-up is a pill at the front of the row, like the coins and the time; the map hangs under the row, flush with Pause
                    if touch { VStack(alignment: .trailing, spacing: 10) { HStack(spacing: 10) { TimePanel(kind: kind, powers: true); if !app.paused { PauseButton() } }; MiniMap(small: c) } }
                    else { if app.pauseButton && !app.paused { PauseButton().padding(.trailing, 2).arrive(.opacity.combined(with: .scale(scale: 0.9))) }; TimePanel(kind: kind) } }.safe(app, bottom: false)
                Spacer(); if !touch { HStack(alignment: .bottom) { MiniMap(); Spacer(); Gauge() }.safe(app, top: false) } }.padding(c ? 14 : 22)
            #if os(macOS)
            if field && !touch { HStack { Standings(); Spacer() }.padding(.leading, c ? 14 : 22).safeEven(app) }
            #endif
            if touch { TouchControlsView() }
            // Popups: top middle, under the place, lap and time (and under the Sandbox badge), so they never cover the road
            let top = app.topInset + app.edges.top + (c ? 62 : 74) + (app.sandbox || app.soundNotice ? 46 : 0)
            GlassEffectContainer(spacing: 6) { VStack(spacing: 6) { ForEach(app.popups) { p in Label(p.text, systemImage: p.symbol).font(.round(18)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 40).glassEffect(.regular.tint(app.tint.opacity(0.5)), in: .capsule)
                .keyframeAnimator(initialValue: CGFloat(1), trigger: p.bumps) { v, k in v.scaleEffect(k) } keyframes: { _ in SpringKeyframe(1.12, duration: 0.1); SpringKeyframe(1, duration: 0.35) }
                .arrive(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity.combined(with: .scale(scale: 0.9)))) } } }
                .frame(maxHeight: .infinity, alignment: .top).padding(.top, top).allowsHitTesting(false)
            VStack(spacing: 10) { Spacer().frame(height: max(120, app.popups.isEmpty ? 0 : top + CGFloat(app.popups.count)*46 + 6)) // the lap banner stays in the middle, just clear of any popups
                if let b = app.banner { Text(b).font(.round(c ? 58 : 72, .black)).lineLimit(1).fixedSize() /* its own width, always: squeezed mid-animation it was cut to "Fini…" */.foregroundStyle(.white).shadow(color: app.tint, radius: 0, y: 4).legible().arrive(.asymmetric(insertion: .scale(scale: 0.4).combined(with: .opacity), removal: .move(edge: .top).combined(with: .opacity))) }
                if app.restartSince != nil && !app.paused { RestartHold().arrive(.scale(scale: 0.8).combined(with: .opacity)) }
                if h.wrongWay { Label("Wrong way", systemImage: "arrow.uturn.left").font(.round(24)).foregroundStyle(.white).padding(.horizontal, 24).frame(height: 56).glassEffect(.regular.tint(Color(hex: 0xE8304E).opacity(0.8)), in: .capsule).arrive(.scale.combined(with: .opacity)) }
                Spacer() }.animation(.spring(duration: 0.4, bounce: 0.35), value: h.wrongWay)
            if let n = app.count { let c = n; Text(c).font(.round((c == "GO" ? 190 : 210)*(app.compact ? 0.78 : 1), .black)).foregroundStyle(LinearGradient(colors: c == "GO" ? [app.tint2, app.tint] : [.white, Color(hex: 0xFFE3EE)], startPoint: .top, endPoint: .bottom)).shadow(color: .white.opacity(c == "GO" ? 0.9 : 0), radius: 2).legible().id(c).arrive(.asymmetric(insertion: .scale(scale: 2.2).combined(with: .opacity), removal: .scale(scale: 0.6).combined(with: .opacity))).offset(y: -60) }
            // Touch controls label themselves at the start, beside the buttons, rather than in a strip across the bottom
            VStack { Spacer(); if app.hints && !touch { ControlsHint().arrive(.move(edge: .bottom).combined(with: .opacity)) } else if let l = app.lesson, !app.paused { LessonView(card: l).scaleEffect(c ? 0.88 : 1, anchor: .bottom).arrive(.move(edge: .bottom).combined(with: .opacity)) } }.padding(.bottom, c ? 10 : 34).safe(app, top: false)
        }
    } }

struct PauseButton: View { @Environment(AppModel.self) var app
    var body: some View {
        if app.touchActive { IconButton(symbol: "pause.fill", label: "Pause") { app.setPaused(true) } } // a finger: a circle the size of the bar's other controls, with a bigger tap area
        else { Button { app.setPaused(true) } label: { HStack(spacing: 10) { Image(systemName: "pause.fill").font(.system(size: 14, weight: .bold)); Hint(.pause) }.foregroundStyle(.white).padding(.leading, 14).padding(.trailing, 8).frame(height: barHeight).contentShape(.capsule) }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule).onHover { app.onPauseButton = $0 }.help("Pause").accessibilityLabel("Pause") } } }
struct PlaceBadge: View { @Environment(AppModel.self) var app
    var body: some View { let p = app.hud.place, k: CGFloat = app.compact ? 0.76 : 1
        HStack(alignment: .firstTextBaseline, spacing: 2) { Text("\(p + 1)").font(.round(84*k, .black)).contentTransition(.numericText(value: Double(-p))); Text(["st","nd","rd"].indices.contains(p) ? ["st","nd","rd"][p] : "th").font(.round(30*k, .black)); Text("of \(app.hud.field)").font(.round(17, .semibold)).opacity(0.75).padding(.leading, 6) }
            .foregroundStyle(p == 0 ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF6C0), Color(hex: 0xFFC23E)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white)).shadow(color: .black.opacity(0.45), radius: 8, y: 3).padding(.leading, 6).padding(.top, 8).accessibilityElement(children: .combine) } }
struct TimePanel: View { let kind: EventKind; var powers = false; @Environment(AppModel.self) var app
    var body: some View { let h = app.hud, low = (h.timeLeft ?? 99) < 10
        GlassEffectContainer(spacing: 10) { HStack(spacing: 10) {
            if powers { if h.shield > 0 { power("shield.fill", h.shield, Color(hex: 0x8FE8FF), "Shield") }; if h.magnet > 0 { power("dot.radiowaves.left.and.right", h.magnet, Color(hex: 0xFFD25E), "Magnet") } }
            if kind != .free { HStack(spacing: 7) { CoinIcon(size: 19).scaleEffect(h.coinPop && !Motion.calm ? 1.22 : 1) /* not with Reduce Motion */; Text("\(h.coins)") ; if kind == .rush, let g = EventSpec.rushGoals[app.worldIndex].first(where: { $0 > h.coins }) { Text("/ \(g)").opacity(0.6) } }.padding(.horizontal, 13).frame(height: barHeight).glassEffect(.regular, in: .capsule) } // every coin you pick up is banked at the finish, so it's counted; a free race banks nothing. The number changes at once: coins can come a frame apart, too fast for any roll to finish // every coin you pick up is banked at the finish, so it's counted; a free race banks nothing
            if kind != .rush { HStack(spacing: 7) { Image(systemName: "flag.checkered").font(.system(size: 13, weight: .bold)); HStack(spacing: 4) { Text("\(h.lap)").contentTransition(.numericText()); Text("/ \(h.laps)").opacity(0.6) } }.padding(.horizontal, 13).frame(height: barHeight).glassEffect(.regular, in: .capsule) }
            Text(timeText(h.timeLeft ?? h.time)).frame(width: 80).padding(.horizontal, 12).frame(height: barHeight).glassEffect(low ? .regular.tint(Color(hex: 0xE8304E).opacity(0.8)) : .regular, in: .capsule) /* the last seconds only turn it red: growing would push it toward the edge and into the pill beside it */
        }.font(.round(17).monospacedDigit()).foregroundStyle(.white) }.fixedSize() /* every pill at its own width: a long row grows to the left instead of squeezing the numbers out */.animation(.spring(duration: 0.4, bounce: 0.3), value: h.shield > 0).animation(.spring(duration: 0.4, bounce: 0.3), value: h.magnet > 0) }
    /// A power-up that's running: its picture and a bar that runs down with it.
    private func power(_ symbol: String, _ left: Float, _ c: Color, _ name: String) -> some View {
        HStack(spacing: 8) { Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(c)
            Capsule().fill(.white.opacity(0.2)).frame(width: 34, height: 6).overlay(alignment: .leading) { Capsule().fill(c).frame(width: 34*CGFloat(min(1, max(0, left))), height: 6) } }
        .padding(.horizontal, 13).frame(height: barHeight).glassEffect(.regular, in: .capsule).transition(.scale(scale: 0.6).combined(with: .opacity)).accessibilityElement().accessibilityLabel(name)
    } }
/// The boost tank as a ring, on the gauge and on the touch Boost button. One flame colour, whoever races: the drift's charge has
/// white, blue and pink. It glows while boosting, breathes when full (boost now, even through a drift), and dims while Boost is held
/// in a drift, which then isn't filling the tank.
struct TankRing: View { let tank: Float, boosting: Bool, paused: Bool; var span: CGFloat = 1; let width: CGFloat; var turn: Double = -90
    static let color = Color(hex: 0xFF9A2E)
    var body: some View { let full = tank > 0.97, breathe = full && !boosting && !Motion.calm
        TimelineView(.animation(paused: !breathe)) { tl in let b = breathe ? 0.5 + 0.5*sin(tl.date.timeIntervalSinceReferenceDate*3.4) : 1 // only runs while full: nothing to redraw otherwise
            Circle().trim(from: 0, to: span*CGFloat(max(0.001, tank))).stroke(TankRing.color, style: .init(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(turn))
                .shadow(color: TankRing.color.opacity(boosting ? 1 : full ? 0.5 + 0.5*b : 0), radius: boosting ? 9 : 5 + 7*b)
        }.opacity(paused ? 0.38 : 1).animation(.smooth(duration: 0.3), value: tank).animation(.easeOut(duration: 0.2), value: paused)
    } }
struct Standings: View { @Environment(AppModel.self) var app
    // Faces only: the bigger, ringed one is you. Every row is the same square, so the smaller faces sit centred under yours.
    var body: some View { VStack(spacing: 5) { ForEach(Array(app.hud.order.enumerated()), id: \.element) { i, id in let me = id == app.save.racer, k: CGFloat = app.compact ? 0.8 : 1; Portrait(id: id, size: (me ? 44 : 34)*k, ring: me ? .white : nil).frame(width: 44*k, height: 44*k).zIndex(me ? 1 : 0).accessibilityElement().accessibilityLabel("\(i + 1). \(Racer.all[id].name)\(me ? ", you" : "")") } } } }
struct MiniMap: View { var small = false; @Environment(AppModel.self) var app
    var body: some View { let pts = app.map, dots = app.hud.dots
        // The panel hugs each track's own outline, with the same margin all round and room for the dots.
        let xs = pts.map { CGFloat($0.x) }, zs = pts.map { CGFloat($0.y) }, x0 = xs.min() ?? 0, z0 = zs.min() ?? 0, w = max(1, (xs.max() ?? 1) - x0), d = max(1, (zs.max() ?? 1) - z0), k: CGFloat = small ? 0.72 : 1, s = min(0.43, 180/w, 132/d)*k, edge: CGFloat = small ? 13 : 17
        Canvas { c, _ in
            func q(_ x: Float, _ z: Float) -> CGPoint { CGPoint(x: edge + (CGFloat(x) - x0)*s, y: edge + (CGFloat(z) - z0)*s) }
            var p = Path(); p.addLines(pts.map { q($0.x, $0.y) }); p.closeSubpath(); c.stroke(p, with: .color(.black.opacity(0.25)), style: .init(lineWidth: 10, lineJoin: .round)); c.stroke(p, with: .color(.white.opacity(0.9)), style: .init(lineWidth: 5.5, lineJoin: .round))
            for d in dots.sorted(by: { !$0.isPlayer && $1.isPlayer }) { let r: CGFloat = d.isPlayer ? 8 : 5.5, o = q(d.x, d.z), e = Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r*2, height: r*2)); c.fill(e, with: .color(d.isPlayer ? app.tint : Color(hex: Racer.all[d.id].fur))); c.stroke(e, with: .color(.white), lineWidth: d.isPlayer ? 3 : 1.5) }
        }.frame(width: w*s + edge*2, height: d*s + edge*2).glassEffect(.regular, in: .rect(cornerRadius: 26)).accessibilityHidden(true) } }
/// Speed in the middle, boost tank round the outside.
struct Gauge: View { @Environment(AppModel.self) var app
    var body: some View { let h = app.hud, full = h.tank > 0.97
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .trailing, spacing: 8) { if h.shield > 0 { power("shield.fill", h.shield, Color(hex: 0x8FE8FF)) }; if h.magnet > 0 { power("dot.radiowaves.left.and.right", h.magnet, Color(hex: 0xFFD25E)) } }.animation(.spring(duration: 0.4, bounce: 0.4), value: h.shield > 0).animation(.spring(duration: 0.4, bounce: 0.4), value: h.magnet > 0)
            if h.moving { ZStack {
                Circle().trim(from: 0, to: 0.75).stroke(.white.opacity(0.16), style: .init(lineWidth: 13, lineCap: .round)).rotationEffect(.degrees(135))
                TankRing(tank: h.tank, boosting: h.boosting, paused: h.tankPaused, span: 0.75, width: 13, turn: 135)
                if h.charge > 0 { TimelineView(.animation(paused: h.charge >= 1 && h.chargeFrom >= 1)) { tl in // the drift charging: a thin arc, white to blue to pink, marked where the burst gets bigger
                    let x = h.chargeShown(at: tl.date) // worked out every frame, at the screen's own rate
                    ZStack {
                        Circle().trim(from: 0, to: 0.75).stroke(.white.opacity(0.14), style: .init(lineWidth: 5, lineCap: .round))
                        Circle().trim(from: 0, to: 0.75*CGFloat(x)).stroke(Gauge.charged(x), style: .init(lineWidth: 5, lineCap: .round))
                        ForEach([Drift.blue/Drift.pink, 1], id: \.self) { m in Circle().trim(from: 0.75*CGFloat(m) - 0.004, to: 0.75*CGFloat(m) + 0.004).stroke(.white.opacity(x >= m ? 0.95 : 0.5), style: .init(lineWidth: 11)) }
                    }.rotationEffect(.degrees(135))
                }.padding(19).transition(.opacity) }
                Text("\(h.speed)").font(.round(24, .heavy).monospacedDigit()).opacity(0.8).contentTransition(.identity) // small: the ring is what matters
                HStack(spacing: 6) { Image(systemName: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(h.boosting ? TankRing.color : .white) }.offset(y: 54).opacity(h.tank > 0.12 ? 1 : 0.35).scaleEffect(full ? 1.08 : 1)
            }.foregroundStyle(.white).frame(width: 132, height: 132).padding(18).glassEffect(.regular, in: .circle).animation(.smooth(duration: 0.3), value: h.tank) /* a spring keeps its momentum when a new value interrupts it: coins swell the ring, filling and draining glide */.animation(.easeOut(duration: 0.2), value: h.charge > 0).scaleEffect(h.boosting ? 1.05 : 1).arrive(.opacity.combined(with: .scale(scale: 0.9))) }
        } }
    /// The drift's colour as it charges: white, then the blue of the first burst, then the pink of the big one, blended rather than switched.
    static func charged(_ x: Float) -> Color { let blue = Color(hex: 0x3FC0FF), pink = Color(hex: 0xFF5FB8), m = Drift.blue/Drift.pink; return x < m ? Color.white.mix(with: blue, by: Double(x/m)) : blue.mix(with: pink, by: Double((x - m)/(1 - m))) }
    private func power(_ s: String, _ v: Float, _ c: Color) -> some View { ZStack { Circle().trim(from: 0, to: CGFloat(v)).stroke(c, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(5); Image(systemName: s).font(.system(size: 19, weight: .bold)).foregroundStyle(.white) }.frame(width: 58, height: 58).glassEffect(.regular, in: .circle).arrive(.scale.combined(with: .opacity)) } }

struct ResultsView: View { let o: Outcome; @Environment(AppModel.self) var app
    @State private var stars = 0
    @State private var shown = 0
    @State private var total = 0
    @State private var natural: CGFloat = 1
    private var title: String { if let p = o.place { return ["You win","2nd place","3rd place","4th place","5th place","6th place"][p] }; return o.stars == 3 ? "All goals met" : o.stars > 0 ? "Goal met" : "Goal missed" }
    private var subtitle: String { "\(Theme.all[o.spec.world].name), \(o.spec.kind.title)" }
    private var lines: [(String, String, Int)] { var l = [("centsign.circle.fill", "Coins collected", o.tally.coins), ("trophy.fill", o.spec.kind == .race ? "Finishing bonus" : "Event bonus", o.prize)]; if o.starBonus > 0 { l.append(("star.fill", "New stars", o.starBonus)) }; for m in o.missions { l.append((m.symbol, m.title, m.reward)) }; return l }
    var body: some View { let c = app.compact
        ZStack { TopBar(back: { app.leaveRace() })
            GeometryReader { geo in let gap = (c ? 12 : 22) + app.edges.bottom, top = Bar.bottom(app) + gap, room = geo.size.height - top - gap // below the wallet, the same gap under the bar as under the panel; long results shrink to fit
                // A phone: the result on the left, what it earned and what's next on the right, both columns the same height.
                // A race's standings fill the left; otherwise the badges go under the title and the stars and score sit in the middle.
                Group { if c { HStack(alignment: .top, spacing: 36) {
                        VStack(alignment: .leading, spacing: 14) { header; if race { standings } else { Spacer(minLength: 6); standings; Spacer(minLength: 6) } }.frame(width: 330).frame(maxHeight: .infinity, alignment: .top)
                        VStack(alignment: .leading, spacing: 16) { extras; Spacer(minLength: 14); buttons }.frame(width: 330).frame(maxHeight: .infinity, alignment: .top) }.fixedSize(horizontal: false, vertical: true) }
                    else { VStack(alignment: .leading, spacing: 18) { header; standings; extras; buttons }.frame(width: 420) } }
                .foregroundStyle(.white).padding(c ? 28 : 24).fixedSize().panel(34).measured("results-panel").onGeometryChange(for: CGFloat.self) { $0.size.height } action: { natural = $0 }
                    .scaleEffect(min(1, room/natural), anchor: .topTrailing).offset(x: -(Bar.side(c) + app.edges.trailing), y: top + max(0, (room - natural)/2)).frame(width: geo.size.width, height: geo.size.height, alignment: .topTrailing)
            }
        }.task {
            for i in 0..<9 { try? await Task.sleep(for: .milliseconds(80)); withAnimation(Motion.of(.spring(duration: 0.45, bounce: 0.3))) { shown = i + 1 } }
            for i in 0..<o.stars { try? await Task.sleep(for: .milliseconds(330)); withAnimation(Motion.of(.spring(duration: 0.5, bounce: 0.6))) { stars = i + 1 }; app.sound?.play(.star) }
            withAnimation(Motion.of(.easeOut(duration: 0.9))) { total = o.total }
        }
    }
    private var race: Bool { o.spec.kind == .race }
    private var badgesUp: Bool { app.compact && !race }   // a phone without standings: the badges go under the title
    @ViewBuilder private var badges: some View { if o.isBest || o.unlocked != nil { HStack(spacing: 8) { if o.isBest { Label("New record", systemImage: "crown.fill").modifier(Chip(c: Color(hex: 0xFFB020))) }; if let u = o.unlocked { Label("\(u) is open", systemImage: "lock.open.fill").modifier(Chip(c: app.tint)) } } } }
    private var header: some View { VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) { Text(title).font(.round(38, .black)).minimumScaleFactor(0.7).lineLimit(1).panelTitle(38); Text(subtitle).font(.round(15, .medium)).opacity(0.75); if badgesUp { badges.padding(.top, 8) } }
                    HStack(spacing: 14) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: (i == 1 ? 66 : 52)*(app.compact && race ? 0.8 : 1), weight: .black)).foregroundStyle(i < stars ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF6B8), Color(hex: 0xFFB020)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.14))).shadow(color: i < stars ? Color(hex: 0xFFB020).opacity(0.8) : .clear, radius: 14).scaleEffect(i < stars ? 1 : 0.8).rotationEffect(.degrees(i < stars || app.calm ? 0 : -25)).offset(y: i == 1 ? -5 : 4) } }.frame(maxWidth: .infinity).padding(.vertical, 4) } }
    @ViewBuilder private var standings: some View {
                    if race { VStack(spacing: 3) { ForEach(Array(o.rows.enumerated()), id: \.offset) { i, r in let me = r.racer == app.save.racer; HStack(spacing: 10) { Text("\(i + 1)").font(.round(15, .black)).frame(width: 18); Portrait(id: r.racer, size: 28); Text(Racer.all[r.racer].name).font(.round(15, me ? .black : .semibold)); Spacer(); Text(r.time.map { timeText($0) } ?? "").font(.round(14, .semibold).monospacedDigit()).opacity(0.85) }.padding(.horizontal, 12).frame(height: app.compact ? 33 : 36).background(me ? AnyShapeStyle(app.tint.opacity(0.75)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 12)).opacity(shown > i ? 1 : 0).offset(x: shown > i || app.calm ? 0 : 60) } } }
                    else { HStack { Image(systemName: o.spec.kind.symbol).font(.system(size: 24, weight: .bold)); Text(o.time.map { timeText($0) } ?? "\(o.tally.coins) coins").font(.round(40, .black).monospacedDigit()) }.frame(maxWidth: .infinity) } }
    private var extras: some View { VStack(alignment: .leading, spacing: 18) {
                    if !badgesUp { badges }
                    VStack(spacing: app.compact ? 12 : 8) { ForEach(Array(lines.enumerated()), id: \.offset) { i, l in HStack(spacing: 10) { Image(systemName: l.0).frame(width: 20); Text(l.1); Spacer(); Text("+\(l.2)").monospacedDigit() }.font(.round(14, .semibold)).opacity(shown > i + 2 ? 0.9 : 0) }
                        Divider().overlay(.white.opacity(0.3)); HStack { Text("Earned").font(.round(18)); Spacer(); CoinIcon(size: 26); Text("\(total)").font(.round(26, .black).monospacedDigit()).contentTransition(.numericText(value: Double(total))) } } } }
    private var buttons: some View {
                    HStack(spacing: 10) { Button { app.startEvent() } label: { HStack(spacing: 8) { Image(systemName: "arrow.counterclockwise"); Text("Try again"); if app.focusShown { Hint(.restart) } }.font(.round(17)).fixedSize().padding(.horizontal, 20).frame(height: tap(48)).background(.white.opacity(0.16), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight())
                        Button { app.playNext() } label: { HStack(spacing: 8) { Text(app.next == nil ? "Continue" : "Next event"); Image(systemName: "arrow.right"); if app.focusShown { Hint(.confirm, ink: Color(hex: 0x2A1E44)) } }.font(.round(17)).foregroundStyle(Color(hex: 0x2A1E44)).frame(maxWidth: .infinity).frame(height: tap(48)).background(.white, in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight(dark: true)) }
    } }
struct Chip: ViewModifier { let c: Color; func body(content: Content) -> some View { content.font(.round(13)).lineLimit(1).padding(.horizontal, 12).frame(height: 30).background(c.opacity(0.6), in: .capsule) } }

private var outlines: [Int: [V2]] = [:]
extension Track { var outline: [V2] { stride(from: 0, to: count, by: 6).map { V2(flat[$0].x, flat[$0].z) } } }
extension Theme { var outline: [V2] { if let o = outlines[id] { return o }; let o = Track(self).outline; outlines[id] = o; return o } }
