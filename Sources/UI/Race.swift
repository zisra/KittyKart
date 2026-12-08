import SwiftUI

struct RaceView: View { @Environment(AppModel.self) var app
    var body: some View {
        let h = app.hud, kind = app.event.kind
        ZStack {
            RadialGradient(colors: [.clear, app.tint.opacity(0.55)], center: .center, startRadius: 320, endRadius: 900).opacity(h.boosting ? 1 : 0).allowsHitTesting(false)
            RadialGradient(colors: [.clear, Color(hex: 0xFF3A5E).opacity(0.75)], center: .center, startRadius: 200, endRadius: 800).opacity(app.hit ? 1 : 0).allowsHitTesting(false)
            VStack { HStack(alignment: .top) { if kind == .race { PlaceBadge().padding(.top, 14) }; Spacer(); TimePanel(kind: kind) }; Spacer(); HStack(alignment: .bottom) { MiniMap(); Spacer(); Gauge() } }.padding(22)
            if kind == .race { HStack { Standings(); Spacer() }.padding(.leading, 22) }
            VStack(spacing: 10) { Spacer().frame(height: 120)
                if let b = app.banner { Text(b).font(.round(72, .black)).foregroundStyle(.white).shadow(color: app.tint, radius: 0, y: 4).legible().transition(.asymmetric(insertion: .scale(scale: 0.4).combined(with: .opacity), removal: .move(edge: .top).combined(with: .opacity))) }
                if h.wrongWay { Label("Wrong way", systemImage: "arrow.uturn.left").font(.round(24)).foregroundStyle(.white).padding(.horizontal, 24).frame(height: 56).glassEffect(.regular.tint(Color(hex: 0xE8304E).opacity(0.8)), in: .capsule).transition(.scale.combined(with: .opacity)) }
                GlassEffectContainer(spacing: 8) { VStack(spacing: 8) { ForEach(app.popups) { p in Label(p.text, systemImage: p.symbol).font(.round(19)).foregroundStyle(.white).padding(.horizontal, 20).frame(height: 44).glassEffect(.regular.tint(app.tint.opacity(0.5)), in: .capsule).transition(.asymmetric(insertion: .scale(scale: 0.5).combined(with: .opacity), removal: .move(edge: .top).combined(with: .opacity))) } } }
                Spacer() }.animation(.spring(duration: 0.4, bounce: 0.35), value: h.wrongWay)
            if let c = app.count { Text(c).font(.round(c == "GO" ? 190 : 210, .black)).foregroundStyle(LinearGradient(colors: c == "GO" ? [app.tint2, app.tint] : [.white, Color(hex: 0xFFE3EE)], startPoint: .top, endPoint: .bottom)).shadow(color: .white.opacity(c == "GO" ? 0.9 : 0), radius: 2).legible().id(c).transition(.asymmetric(insertion: .scale(scale: 2.2).combined(with: .opacity), removal: .scale(scale: 0.6).combined(with: .opacity))).offset(y: -60) }
            VStack { Spacer(); if app.hints { ControlsHint().transition(.move(edge: .bottom).combined(with: .opacity)) } }.padding(.bottom, 34)
        }
    } }

struct PlaceBadge: View { @Environment(AppModel.self) var app
    var body: some View { let p = app.hud.place
        HStack(alignment: .firstTextBaseline, spacing: 2) { Text("\(p + 1)").font(.round(84, .black)).contentTransition(.numericText(value: Double(-p))); Text(["st","nd","rd"].indices.contains(p) ? ["st","nd","rd"][p] : "th").font(.round(30, .black)); Text("of \(app.hud.field)").font(.round(17, .semibold)).opacity(0.75).padding(.leading, 6) }
            .foregroundStyle(p == 0 ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF6C0), Color(hex: 0xFFC23E)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white)).shadow(color: .black.opacity(0.45), radius: 8, y: 3).padding(.leading, 6).padding(.top, 8).accessibilityElement(children: .combine) } }
struct TimePanel: View { let kind: EventKind; @Environment(AppModel.self) var app
    var body: some View { let h = app.hud, low = (h.timeLeft ?? 99) < 10
        GlassEffectContainer(spacing: 10) { HStack(spacing: 10) {
            HStack(spacing: 7) { CoinIcon(size: 24); Text("\(h.coins)").contentTransition(.numericText(value: Double(h.coins))) ; if kind == .rush, let g = EventSpec.rushGoals[app.worldIndex].first(where: { $0 > h.coins }) { Text("/ \(g)").opacity(0.6) } }.padding(.horizontal, 16).frame(height: 46).glassEffect(.regular, in: .capsule).animation(.spring(duration: 0.25), value: h.coins)
            if kind != .rush { HStack(spacing: 7) { Image(systemName: "flag.checkered").font(.system(size: 15, weight: .bold)); HStack(spacing: 5) { Text("\(h.lap)").contentTransition(.numericText()); Text("/ \(h.laps)").opacity(0.6) } }.padding(.horizontal, 16).frame(height: 46).glassEffect(.regular, in: .capsule) }
            Text(timeText(h.timeLeft ?? h.time)).frame(width: 96).padding(.horizontal, 14).frame(height: 46).glassEffect(low ? .regular.tint(Color(hex: 0xE8304E).opacity(0.8)) : .regular, in: .capsule).scaleEffect(low ? 1.08 : 1)
        }.font(.round(20).monospacedDigit()).foregroundStyle(.white) } } }
struct Standings: View { @Environment(AppModel.self) var app
    var body: some View { VStack(alignment: .leading, spacing: 5) { ForEach(Array(app.hud.order.enumerated()), id: \.element) { i, id in let me = id == app.save.racer; HStack(spacing: 8) { Portrait(id: id, size: me ? 44 : 34, ring: me ? .white : nil); if me { Text(Racer.all[id].name).font(.round(14)).foregroundStyle(.white).legible() } }.frame(height: 44).zIndex(me ? 1 : 0) } } } }
struct MiniMap: View { @Environment(AppModel.self) var app
    var body: some View { let pts = Theme.all[app.worldIndex].outline, dots = app.hud.dots
        Canvas { c, size in
            func q(_ x: Float, _ z: Float) -> CGPoint { CGPoint(x: size.width/2 + CGFloat(x)*size.width/440, y: size.height/2 + CGFloat(z)*size.width/440) }
            var p = Path(); p.addLines(pts.map { q($0.x, $0.y) }); p.closeSubpath(); c.stroke(p, with: .color(.black.opacity(0.25)), style: .init(lineWidth: 10, lineJoin: .round)); c.stroke(p, with: .color(.white.opacity(0.9)), style: .init(lineWidth: 5.5, lineJoin: .round))
            for d in dots.sorted(by: { !$0.isPlayer && $1.isPlayer }) { let r: CGFloat = d.isPlayer ? 8 : 5.5, o = q(d.x, d.z), e = Path(ellipseIn: CGRect(x: o.x - r, y: o.y - r, width: r*2, height: r*2)); c.fill(e, with: .color(d.isPlayer ? app.tint : Color(hex: Racer.all[d.id].fur))); c.stroke(e, with: .color(.white), lineWidth: d.isPlayer ? 3 : 1.5) }
        }.frame(width: 190, height: 150).padding(8).glassEffect(.regular, in: .rect(cornerRadius: 30)).accessibilityHidden(true) } }
/// Speed in the middle, boost tank round the outside.
struct Gauge: View { @Environment(AppModel.self) var app
    var body: some View { let h = app.hud, full = h.tank > 0.97
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .trailing, spacing: 8) { if h.shield > 0 { power("shield.fill", h.shield, Color(hex: 0x8FE8FF)) }; if h.magnet > 0 { power("dot.radiowaves.left.and.right", h.magnet, Color(hex: 0xFFD25E)) } }.animation(.spring(duration: 0.4, bounce: 0.4), value: h.shield > 0).animation(.spring(duration: 0.4, bounce: 0.4), value: h.magnet > 0)
            ZStack {
                Circle().trim(from: 0, to: 0.75).stroke(.white.opacity(0.16), style: .init(lineWidth: 13, lineCap: .round)).rotationEffect(.degrees(135))
                Circle().trim(from: 0, to: 0.75*CGFloat(max(0.001, h.tank))).stroke(AngularGradient(colors: [app.tint2, app.tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(270)), style: .init(lineWidth: 13, lineCap: .round)).rotationEffect(.degrees(135)).shadow(color: app.tint.opacity(h.boosting || full ? 1 : 0), radius: 9)
                VStack(spacing: -4) { Text("\(h.speed)").font(.round(46, .black).monospacedDigit()).contentTransition(.identity); Text("km/h").font(.round(13, .semibold)).opacity(0.7) }.offset(y: -4)
                HStack(spacing: 6) { Image(systemName: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(h.boosting ? app.tint2 : .white); Keycap("space") }.offset(y: 62).opacity(h.tank > 0.12 ? 1 : 0.35).scaleEffect(full ? 1.08 : 1)
            }.foregroundStyle(.white).frame(width: 150, height: 150).padding(20).glassEffect(h.drift > 1 ? .regular.tint((h.drift > 2 ? Color(hex: 0xFF5FB8) : Color(hex: 0x3FC0FF)).opacity(0.5)) : .regular, in: .circle).scaleEffect(h.boosting ? 1.05 : 1)
        } }
    private func power(_ s: String, _ v: Float, _ c: Color) -> some View { ZStack { Circle().trim(from: 0, to: CGFloat(v)).stroke(c, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(5); Image(systemName: s).font(.system(size: 19, weight: .bold)).foregroundStyle(.white) }.frame(width: 58, height: 58).glassEffect(.regular, in: .circle).transition(.scale.combined(with: .opacity)) } }

struct ResultsView: View { let o: Outcome; @Environment(AppModel.self) var app
    @State private var stars = 0
    @State private var shown = 0
    @State private var total = 0
    @State private var natural: CGFloat = 1
    private var title: String { if let p = o.place { return ["Purrfect win","So close","On the podium","Just missed it","Keep chasing","Rematch?"][p] }; return o.stars == 3 ? "Flawless" : o.stars > 0 ? "Nicely done" : "Nearly there" }
    private var subtitle: String { "\(Theme.all[o.spec.world].name), \(o.spec.kind.title)" }
    private var lines: [(String, String, Int)] { var l = [("pawprint.circle.fill", "Coins collected", o.tally.coins), ("trophy.fill", o.spec.kind == .race ? "Finishing bonus" : "Event bonus", o.prize)]; if o.starBonus > 0 { l.append(("star.fill", "New stars", o.starBonus)) }; for m in o.missions { l.append((m.symbol, m.title, m.reward)) }; return l }
    var body: some View {
        ZStack { VStack { HStack { Spacer(); Wallet() }; Spacer() }.padding(24)
            GeometryReader { geo in let room = geo.size.height - 78 - 22 // below the wallet; long results shrink to fit
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) { Text(title).font(.round(38, .black)).minimumScaleFactor(0.7).lineLimit(1); Text(subtitle).font(.round(15, .medium)).opacity(0.75) }
                    HStack(spacing: 14) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: i == 1 ? 66 : 52, weight: .black)).foregroundStyle(i < stars ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF6B8), Color(hex: 0xFFB020)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.14))).shadow(color: i < stars ? Color(hex: 0xFFB020).opacity(0.8) : .clear, radius: 14).scaleEffect(i < stars ? 1 : 0.8).rotationEffect(.degrees(i < stars ? 0 : -25)).offset(y: i == 1 ? -5 : 4) } }.frame(maxWidth: .infinity).padding(.vertical, 4)
                    if o.spec.kind == .race { VStack(spacing: 3) { ForEach(Array(o.rows.enumerated()), id: \.offset) { i, r in let me = r.racer == app.save.racer; HStack(spacing: 10) { Text("\(i + 1)").font(.round(15, .black)).frame(width: 18); Portrait(id: r.racer, size: 28); Text(Racer.all[r.racer].name).font(.round(15, me ? .black : .semibold)); Spacer(); Text(r.time.map { timeText($0) } ?? "").font(.round(14, .semibold).monospacedDigit()).opacity(0.85) }.padding(.horizontal, 12).frame(height: 36).background(me ? AnyShapeStyle(app.tint.opacity(0.75)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 12)).opacity(shown > i ? 1 : 0).offset(x: shown > i ? 0 : 60) } } }
                    else { HStack { Image(systemName: o.spec.kind.symbol).font(.system(size: 24, weight: .bold)); Text(o.time.map { timeText($0) } ?? "\(o.tally.coins) coins").font(.round(40, .black).monospacedDigit()) }.frame(maxWidth: .infinity) }
                    if o.isBest || o.unlocked != nil { HStack(spacing: 8) { if o.isBest { Label("New record", systemImage: "crown.fill").modifier(Chip(c: Color(hex: 0xFFB020))) }; if let u = o.unlocked { Label("\(u) is open", systemImage: "lock.open.fill").modifier(Chip(c: app.tint)) } } }
                    VStack(spacing: 8) { ForEach(Array(lines.enumerated()), id: \.offset) { i, l in HStack(spacing: 10) { Image(systemName: l.0).frame(width: 20); Text(l.1); Spacer(); Text("+\(l.2)").monospacedDigit() }.font(.round(14, .semibold)).opacity(shown > i + 2 ? 0.9 : 0) }
                        Divider().overlay(.white.opacity(0.3)); HStack { Text("Earned").font(.round(18)); Spacer(); CoinIcon(size: 26); Text("\(total)").font(.round(26, .black).monospacedDigit()).contentTransition(.numericText(value: Double(total))) } }
                    HStack(spacing: 10) { IconButton(symbol: "map.fill", label: "Worlds") { app.leaveRace() }; IconButton(symbol: "arrow.counterclockwise", label: "Try again") { app.startEvent() }
                        Button { app.playNext() } label: { HStack(spacing: 8) { Text(app.next == nil ? "Continue" : "Next event"); Image(systemName: "arrow.right") }.font(.round(17)).foregroundStyle(Color(hex: 0x2A1E44)).frame(maxWidth: .infinity).frame(height: 48).background(.white, in: .capsule) }.buttonStyle(.plain) }
                }.foregroundStyle(.white).padding(24).frame(width: 420).fixedSize().panel(34).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { natural = $0 }
                    .scaleEffect(min(1, room/natural), anchor: .topTrailing).offset(x: -38, y: 78 + max(0, (room - natural)/2)).frame(width: geo.size.width, height: geo.size.height, alignment: .topTrailing)
            }
        }.task {
            for i in 0..<9 { try? await Task.sleep(for: .milliseconds(80)); withAnimation(.spring(duration: 0.45, bounce: 0.3)) { shown = i + 1 } }
            for i in 0..<o.stars { try? await Task.sleep(for: .milliseconds(330)); withAnimation(.spring(duration: 0.5, bounce: 0.6)) { stars = i + 1 }; app.sound?.play(.star) }
            withAnimation(.easeOut(duration: 0.9)) { total = o.total }
        }
    } }
struct Chip: ViewModifier { let c: Color; func body(content: Content) -> some View { content.font(.round(13)).lineLimit(1).padding(.horizontal, 12).frame(height: 30).background(c.opacity(0.6), in: .capsule) } }

private var outlines: [Int: [V2]] = [:]
extension Theme { var outline: [V2] { if let o = outlines[id] { return o }; let t = Track(self), o = stride(from: 0, to: t.count, by: 6).map { V2(t.flat[$0].x, t.flat[$0].z) }; outlines[id] = o; return o } }
