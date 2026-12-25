import SwiftUI

/// Free race: pick a world's original track or one you drew, the laps and the rivals, and just drive. Nothing is won or lost.
enum FreeRow: Int, CaseIterable { case laps, rivals }
enum FreePage: Int, CaseIterable { case world, track, race; var title: String { ["World", "Track", "Race"][rawValue] } }

struct FreeView: View { @Environment(AppModel.self) var app
    @State private var naming = ""
    @State private var renaming: UUID?   // the drawing whose name is being typed
    @State private var deleting: DrawnTrack?
    private var c: Bool { app.compact }
    private var cw: CGFloat { c ? 150 : 172 }   // every card is the same size, on every page
    private var ch: CGFloat { c ? 120 : 150 }
    private var capH: CGFloat { c ? 44 : 48 }   // room for a name and a note under it
    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.45), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            // The chosen world and track run behind; the choosing happens in one panel along the bottom, a page at a time
            VStack(spacing: 0) {
                Spacer(minLength: Bar.bottom(app) + 8)
                panel
            }.padding(.horizontal, Bar.side(c)).padding(.bottom, c ? 12 : 30).safe(app, top: false)
            TopBar(back: { app.freeBack() }, title: "Free race", pills: false)
            if app.drawing { DrawView().arrive(.opacity.combined(with: .scale(scale: 0.96))) }
        }
        .onChange(of: renaming) { app.typing = renaming != nil } // while a name is typed, the keys are the box's, not the game's
        .onDisappear { app.typing = false }
        .alert("Rename track", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $naming)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Save") { if let id = renaming { app.renameDrawing(id, naming) }; renaming = nil }
        }
        .confirmationDialog("Delete \u{201C}\(deleting?.name ?? "")\u{201D}?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let x = deleting { app.deleteDrawing(x.id) }; deleting = nil }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { Text("The track and its best laps are gone for good.") }
    }
    private var panel: some View { let p = app.freePage
        return VStack(alignment: .leading, spacing: c ? 12 : 16) {
            HStack(spacing: 10) { steps; actions }
            Group { switch p { case .world: worlds; case .track: tracks; case .race: race } }.frame(height: ch).id(p).transition(.opacity.combined(with: .offset(x: 24)))
            if let n = worldNote { Label(n, systemImage: "exclamationmark.circle.fill").font(.round(14, .semibold)).foregroundStyle(Color(hex: 0xFFB3C1)).lineLimit(1).minimumScaleFactor(0.8).padding(.leading, 4) }
        }.foregroundStyle(.white).padding(c ? 14 : 20).frame(maxWidth: c ? .infinity : 980).panel(34).measured("free-panel").frame(maxWidth: .infinity)
    }
    /// The three steps across the top: each says what's chosen in it, and takes you there.
    private var steps: some View { let p = app.freePage, t = app.theme, d = app.drawingChosen
        let values = [t.name, app.free.draw ? d?.name ?? "New drawing" : "Original track", "\(app.free.laps) \(app.free.laps == 1 ? "lap" : "laps"), \(app.free.rivals.title.lowercased())"]
        return HStack(spacing: 6) { ForEach(FreePage.allCases, id: \.rawValue) { s in let on = s == p
            if s != .world { Image(systemName: "chevron.right").font(.system(size: 11, weight: .heavy)).opacity(0.4) }
            Button { app.showFreePage(s) } label: { HStack(spacing: 10) {
                Text("\(s.rawValue + 1)").font(.round(14, .black)).frame(width: 26, height: 26).background(on ? AnyShapeStyle(app.tint) : AnyShapeStyle(.white.opacity(0.16)), in: .circle)
                VStack(alignment: .leading, spacing: 0) { Text(s.title).font(.round(15, .bold)); Text(values[s.rawValue]).font(.round(12, .medium)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8) }; Spacer(minLength: 0) }
                .padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: tap(46)).background(.white.opacity(on ? 0.16 : 0), in: .rect(cornerRadius: 16)).contentShape(.rect(cornerRadius: 16)) }
            .buttonStyle(.plain).modifier(HoverLight()).accessibilityLabel("Step \(s.rawValue + 1), \(s.title): \(values[s.rawValue])").accessibilityAddTraits(on ? .isSelected : []) } }
    }
    /// One card: the same size everywhere, lit when chosen.
    private func card<V: View>(_ on: Bool, label: String, dim: Bool = false, _ act: @escaping () -> Void, @ViewBuilder _ v: () -> V) -> some View {
        Button(action: act) { v().frame(width: cw, height: ch).background(.white.opacity(on ? 0.16 : 0.07)).clipShape(.rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(on ? 0.95 : 0.16), lineWidth: on ? 3 : 1) }.opacity(dim ? 0.55 : 1).contentShape(.rect(cornerRadius: 20)) }
        .buttonStyle(.plain).modifier(HoverLight()).accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func caption(_ t: String, _ note: String? = nil, lock: Bool = false) -> some View {
        HStack(spacing: 5) { if lock { Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)) }; VStack(alignment: .leading, spacing: 0) { Text(t).font(.round(14, .bold)).lineLimit(1).minimumScaleFactor(0.7); if let note { Text(note).font(.round(11, .medium)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8) } }; Spacer(minLength: 0) }.padding(.horizontal, 10).frame(height: capH)
    }
    /// A line of cards that follows the lit one, however it was chosen. A click lights a card and leaves the page at once, and scrolling a page that is leaving freezes the panel, so it waits a moment and checks.
    private func strip<V: View>(_ page: FreePage, _ lit: String, @ViewBuilder _ v: () -> V) -> some View {
        let cards = v()
        return ScrollViewReader { r in ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { cards }.padding(.horizontal, 2) }.clipShape(.rect(cornerRadius: 20)) // a long line is cut at the panel's margin, not over its edge
            .onAppear { r.scrollTo(lit, anchor: .center) }.onChange(of: lit) { DispatchQueue.main.async { if app.freePage == page { withAnimation(Motion.of(.easeOut(duration: 0.2))) { r.scrollTo(lit, anchor: .center) } } } } }
    }
    private var worlds: some View { strip(.world, "\(app.worldIndex)") { ForEach(Theme.all, id: \.id) { w in let open = app.save.worldOpen(w.id)
        card(w.id == app.worldIndex, label: open ? w.name : "\(w.name), locked", dim: !open, { app.freeWorld(w.id) }) { VStack(spacing: 0) {
            Art.image("world-\(w.id)").resizable().interpolation(.high).scaledToFill().frame(width: cw, height: ch - capH).clipped().saturation(open ? 1 : 0.15)
            caption(w.name, open ? nil : "Earn \(w.stars) stars", lock: !open) } }.id("\(w.id)") } } }
    private var tracks: some View { let w = app.worldIndex
        return strip(.track, !app.free.draw ? "original" : app.drawingChosen?.id.uuidString ?? "new") {
            card(!app.free.draw, label: "Original track", { app.freeTrack(nil) }) { VStack(spacing: 0) { Art.image("world-\(w)").resizable().interpolation(.high).scaledToFill().frame(width: cw, height: ch - capH).clipped(); caption("Original track", app.theme.name) } }.id("original")
            ForEach(app.drawings) { d in let fit = app.fit(d.id, w)
                card(app.free.draw && app.free.drawn == d.id, label: d.name, dim: fit != .fits && fit != .checking, { app.freeTrack(d.id) }) { VStack(spacing: 0) { Outline(points: d.points, tint: app.tint).frame(height: ch - capH); caption(d.name, { if case .no = fit { return "Doesn't fit here" }; return d.best(in: w).map { "Best lap \(timeText($0))" } ?? "No laps here yet" }()) } }
                    .contextMenu { edits(d) } // a long press or a right click
                    .overlay(alignment: .topTrailing) { Menu { edits(d) } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).frame(width: 34, height: 34).background(Color(hex: 0x1C1638).opacity(0.6), in: .circle).padding(6).contentShape(.rect) }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("Rename or delete").accessibilityLabel("Rename or delete \(d.name)") }.id(d.id.uuidString)
            }
            card(app.freeDrawNew, label: "Draw a new track", { app.openDrawing() }) { VStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 26, weight: .bold)).frame(width: 52, height: 52).background(.white.opacity(0.14), in: .circle); Text("Draw a track").font(.round(14, .bold)) }.frame(maxWidth: .infinity, maxHeight: .infinity) }.id("new")
        }
    }
    /// Two rows, one over the other, so up and down pick the row and left and right change it. Every choice shows, and any can be clicked.
    private var race: some View { let f = app.free
        return VStack(spacing: 10) {
            row(.laps, "Laps", "flag.checkered") { ForEach(FreeRace.lapRange, id: \.self) { n in
                choice(n == f.laps, n == 1 ? "1 lap" : "\(n) laps", { app.freeStep(.laps, n - f.laps) }) { Text("\(n)").font(.round(c ? 18 : 21, .black).monospacedDigit()) } } }
            row(.rivals, "Rivals", "person.3.fill") { ForEach(FreeRace.Rivals.allCases, id: \.rawValue) { r in
                choice(r == f.rivals, r.title, { app.freeStep(.rivals, r.rawValue - f.rivals.rawValue) }) { HStack(spacing: 7) { Image(systemName: ["person.slash.fill", "tortoise.fill", "figure.run", "hare.fill", "crown.fill"][r.rawValue]).font(.system(size: c ? 14 : 17, weight: .bold)); Text(r.title).font(.round(c ? 13 : 15, .bold)).lineLimit(1).minimumScaleFactor(0.7) }.padding(.horizontal, 6) } } }
        }
    }
    private func row<V: View>(_ r: FreeRow, _ t: String, _ s: String, @ViewBuilder _ v: () -> V) -> some View { let on = app.focusShown && app.freeRow == r
        return HStack(spacing: 6) { Label(t, systemImage: s).font(.round(15, .bold)).opacity(on ? 1 : 0.8).frame(width: c ? 96 : 118, alignment: .leading).padding(.leading, 8); v() }
            .padding(5).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white.opacity(on ? 0.14 : 0.06), in: .rect(cornerRadius: 20)).overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(on ? 0.95 : 0), lineWidth: 3) }
            .contentShape(.rect(cornerRadius: 20)).onContinuousHover { if case .active = $0 { app.point(free: r) } }.accessibilityElement(children: .contain).accessibilityLabel(t)
    }
    private func choice<V: View>(_ on: Bool, _ label: String, _ act: @escaping () -> Void, @ViewBuilder _ v: () -> V) -> some View {
        Button(action: act) { v().frame(maxWidth: .infinity, maxHeight: .infinity).background(on ? AnyShapeStyle(app.tint.opacity(0.9)) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 15)).contentShape(.rect(cornerRadius: 15)) }
            .buttonStyle(.plain).modifier(HoverLight()).accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
    }
    /// The coloured button is always the one Return or A presses, and carries its key: Next, then Start. Start is there on every page for a click.
    private var actions: some View { let p = app.freePage, new = app.freeDrawNew
        return HStack(spacing: 10) {
            if p == .race || !(p == .track && new) { button(new ? "Draw a track" : "Start", new ? "scribble" : "flag.checkered", main: p == .race, dim: blocked) { app.startFree() } }
            if p != .race { button(p == .track && new ? "Draw a track" : "Next", p == .track && new ? "scribble" : "arrow.right", main: true, dim: p == .track && misfit) { app.freeConfirm() } }
        }.fixedSize()
    }
    private func button(_ t: String, _ s: String, main: Bool, dim: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { HStack(spacing: 9) { Image(systemName: s); Text(t); if main && app.focusShown { Hint(.confirm, size: 0.85) } }.font(.round(17, .heavy)).padding(.horizontal, main ? 20 : 18).frame(height: tap(46)).background(main ? AnyShapeStyle(app.tint) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule).opacity(dim ? 0.5 : 1).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight())
    }
    @ViewBuilder private func edits(_ d: DrawnTrack) -> some View {
        Button { naming = d.name; renaming = d.id } label: { Label("Rename", systemImage: "pencil") }
        Button(role: .destructive) { deleting = d } label: { Label("Delete", systemImage: "trash") }
    }
    private var blocked: Bool { guard app.free.draw, let d = app.drawingChosen else { return false }; return app.fit(d.id, app.worldIndex) != .fits }
    /// The chosen drawing can't be raced here at all, rather than still being checked.
    private var misfit: Bool { guard app.free.draw, let d = app.drawingChosen, case .no = app.fit(d.id, app.worldIndex) else { return false }; return true }
    /// Why the chosen drawing can't be raced in this world, if it can't.
    private var worldNote: String? {
        guard app.free.draw, let d = app.drawingChosen else { return nil }
        switch app.fit(d.id, app.worldIndex) { case .fits: return nil; case .checking: return "Fitting your track to this world…"; case .no(let why): return "Doesn't fit \(app.theme.name): \(why.prefix(1).lowercased() + why.dropFirst())" }
    }
}
/// A drawing's loop, fitted to its card.
struct Outline: View { let points: [SIMD2<Float>], tint: Color
    var body: some View { Canvas { g, size in
        guard points.count > 2 else { return }
        let xs = points.map { CGFloat($0.x) }, ys = points.map { CGFloat($0.y) }, x0 = xs.min()!, y0 = ys.min()!, w = max(0.01, xs.max()! - x0), h = max(0.01, ys.max()! - y0), m: CGFloat = 16, k = min((size.width - m*2)/w, (size.height - m*2)/h), ox = (size.width - w*k)/2, oy = (size.height - h*k)/2
        var p = Path(); p.addLines(points.map { CGPoint(x: ox + (CGFloat($0.x) - x0)*k, y: oy + (CGFloat($0.y) - y0)*k) }); p.closeSubpath()
        g.stroke(p, with: .color(tint.opacity(0.55)), style: .init(lineWidth: 9, lineCap: .round, lineJoin: .round)); g.stroke(p, with: .color(.white), style: .init(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }.background(Color(hex: 0x1C1638).opacity(0.45)).accessibilityHidden(true) } }

/// Draw one closed loop with the mouse, trackpad or a finger. It's smoothed into a track and fitted to the world when you press Done.
struct DrawView: View { @Environment(AppModel.self) var app
    @State private var dragging = false
    private var side: CGFloat { app.compact ? 370 : Device.touch ? 480 : 400 }   // an iPad: room for a finger
    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { }
            if app.compact { // a phone: the canvas on the left, everything else beside it
                HStack(alignment: .top, spacing: 20) { canvas
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) { Text("Draw a track").font(.round(28, .black)); Spacer(); IconButton(symbol: "xmark", label: "Cancel") { app.closeDrawing() } }
                        about; Spacer(minLength: 0); problem
                        HStack(spacing: 10) { small("Undo", "arrow.uturn.backward") { app.undoStroke() }.disabled(app.strokes.isEmpty); small("Clear", "trash") { app.clearStrokes() }.disabled(app.strokes.isEmpty) }
                        done.frame(maxWidth: .infinity)
                    }.frame(width: 330).frame(maxHeight: side)
                }.foregroundStyle(.white).padding(20).panel(34).measured("draw-panel")
            } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) { Text("Draw a track").font(.round(30, .black)); Spacer(); IconButton(symbol: "xmark", label: "Cancel") { app.closeDrawing() } }
                about
                canvas
                problem
                HStack(spacing: 10) {
                    small("Undo", "arrow.uturn.backward") { app.undoStroke() }.disabled(app.strokes.isEmpty)
                    small("Clear", "trash") { app.clearStrokes() }.disabled(app.strokes.isEmpty)
                    Spacer()
                    done
                }
            }.foregroundStyle(.white).padding(24).frame(width: side + 48).panel(34).measured("draw-panel")
            }
        }
    }
    private var about: some View {
                Text("Draw one loop \(Device.touch ? "with your finger" : "with the mouse or trackpad"), and finish near where you started. It's smoothed into a track, with hills, a jump and a boost pad added for you.").font(.round(14, .medium)).opacity(0.8).fixedSize(horizontal: false, vertical: true)
    }
    private var problem: some View {
        Label(app.drawProblem?.text ?? " ", systemImage: "exclamationmark.circle.fill").font(.round(15, .semibold)).foregroundStyle(Color(hex: 0xFFB3C1)).fixedSize(horizontal: false, vertical: true).opacity(app.drawProblem == nil ? 0 : 1) // keeps its place, so the panel never jumps
    }
    private var done: some View {
        Button { app.finishDrawing() } label: { Group { if app.drawBusy { ProgressView().controlSize(.small) } else { Label("Done", systemImage: "checkmark") } }.font(.round(17, .heavy)).padding(.horizontal, 26).frame(maxWidth: app.compact ? .infinity : nil).frame(height: tap(44)).background(app.tint, in: .capsule).contentShape(.capsule) }
            .buttonStyle(.plain).disabled(app.strokes.flatMap { $0 }.count < 8).opacity(app.strokes.flatMap { $0 }.count < 8 ? 0.5 : 1)
    }
    private func small(_ t: String, _ s: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: s).font(.round(15, .bold)).padding(.horizontal, 16).frame(height: tap(40)).frame(maxWidth: app.compact ? .infinity : nil).background(.white.opacity(0.14), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain)
    }
    private var canvas: some View {
        Canvas { c, size in
            let k = size.width, all = app.strokes.flatMap { $0 }; func pt(_ p: SIMD2<Float>) -> CGPoint { CGPoint(x: CGFloat(p.x)*k, y: CGFloat(p.y)*k) }
            for i in 1..<8 { let v = k*CGFloat(i)/8; var g = Path(); g.move(to: CGPoint(x: v, y: 0)); g.addLine(to: CGPoint(x: v, y: k)); g.move(to: CGPoint(x: 0, y: v)); g.addLine(to: CGPoint(x: k, y: v)); c.stroke(g, with: .color(.white.opacity(0.06)), lineWidth: 1) }
            guard let first = all.first else { c.draw(Text("Start anywhere").font(.round(16, .semibold)).foregroundStyle(.white.opacity(0.45)), at: CGPoint(x: k/2, y: k/2)); return }
            var road = Path(); road.move(to: pt(first)); for p in all.dropFirst() { road.addLine(to: pt(p)) }
            c.stroke(road, with: .color(app.tint.opacity(0.45)), style: .init(lineWidth: 18, lineCap: .round, lineJoin: .round))
            c.stroke(road, with: .color(.white), style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round))
            if all.count > 2, !dragging { var gap = Path(); gap.move(to: pt(all.last!)); gap.addLine(to: pt(first)); c.stroke(gap, with: .color(.white.opacity(0.5)), style: .init(lineWidth: 3, lineCap: .round, dash: [2, 8])) }
            c.fill(Path(ellipseIn: CGRect(x: pt(first).x - 8, y: pt(first).y - 8, width: 16, height: 16)), with: .color(app.tint2))
            if let at = app.drawProblem?.at { let r: CGFloat = 26; c.stroke(Path(ellipseIn: CGRect(x: pt(at).x - r, y: pt(at).y - r, width: r*2, height: r*2)), with: .color(Color(hex: 0xFF5A7A)), lineWidth: 4) }
        }
        .frame(width: side, height: side).background(Color(hex: 0x1C1638).opacity(0.55), in: .rect(cornerRadius: 22)).clipShape(.rect(cornerRadius: 22))
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in let p = SIMD2(Float(v.location.x/side), Float(v.location.y/side)); app.stroke(p, new: !dragging); dragging = true }
            .onEnded { _ in dragging = false })
        .accessibilityLabel(Device.touch ? "Drawing area. Drag a finger to draw." : "Drawing area. Drawing needs a mouse or trackpad.")
    }
}

/// After a free race: each lap's time, the best one marked, and the whole race.
struct FreeResultsView: View { let o: Outcome; @Environment(AppModel.self) var app
    var body: some View { let laps = o.laps, best = laps.indices.min { laps[$0] < laps[$1] }, record = o.isBest && o.spec.free?.draw == true, drawn = o.spec.free?.draw == true ? app.drawings.first { $0.id == o.spec.free?.drawn } : nil
        ZStack {
            TopBar(back: { app.leaveRace() }, pills: false)
            HStack { Spacer()
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) { Text("Lap times").font(.round(38, .black)).panelTitle(38); Text(drawn.map { "\($0.name) in \(Theme.all[o.spec.world].name)" } ?? Theme.all[o.spec.world].name).font(.round(15, .medium)).opacity(0.75) }
                    VStack(spacing: 6) { ForEach(laps.indices, id: \.self) { i in
                        HStack { Text("Lap \(i + 1)"); if i == best && (laps.count > 1 || record) { Label(record ? "New best" : "Best", systemImage: record ? "trophy.fill" : "sparkles").font(.round(13, .bold)).foregroundStyle(app.tint2) }; Spacer(); Text(timeText(laps[i])).monospacedDigit() }
                            .font(.round(18, .semibold)).padding(.horizontal, 14).frame(height: 40).background(.white.opacity(i == best && (laps.count > 1 || record) ? 0.14 : 0.06), in: .rect(cornerRadius: 14)) } }
                    HStack { Text("Total").font(.round(18)); Spacer(); Text(timeText(o.time ?? laps.reduce(0, +))).font(.round(26, .black).monospacedDigit()) }.padding(.horizontal, 14)
                    HStack(spacing: 12) {
                        Button { app.leaveRace() } label: { HStack(spacing: 8) { Text("Done"); if app.focusShown { Hint(.back) } }.font(.round(17, .bold)).frame(maxWidth: .infinity).frame(height: tap(48)).background(.white.opacity(0.14), in: .capsule) }.buttonStyle(.plain)
                        Button { app.playNext() } label: { HStack(spacing: 8) { Text("Race again"); if app.focusShown { Hint(.confirm) } else { Image(systemName: "arrow.clockwise") } }.font(.round(17, .heavy)).frame(maxWidth: .infinity).frame(height: tap(48)).background(app.tint, in: .capsule) }.buttonStyle(.plain)
                    }
                }.foregroundStyle(.white).padding(24).frame(width: 420).panel(34).measured("free-results-panel").padding(.trailing, Bar.side(app.compact)).safeEven(app)
            }
        }
    }
}
