import SwiftUI

/// Free race: pick a world's original track or one you drew, the laps and the rivals, and just drive. Nothing is won or lost.
enum FreeRow: Int, CaseIterable { case world, layout, drawing, laps, rivals, start }
enum FreePage: Int, CaseIterable { case world, track, race; var title: String { ["World", "Track", "Race"][rawValue] } }

struct FreeView: View { @Environment(AppModel.self) var app
    @State private var naming = ""
    @State private var renaming: UUID?   // the drawing whose name is being typed
    @State private var nameBox = CGRect.zero   // where the name box is, in the window
    @State private var clicks: Any?   // watches for a click outside the name box
    @State private var deleting: DrawnTrack?
    @FocusState private var typing: Bool
    private var c: Bool { app.compact }
    private var cw: CGFloat { c ? 150 : 172 }   // every card is the same size, on every page
    private var ch: CGFloat { c ? 120 : 150 }
    private var capH: CGFloat { c ? 44 : 48 }   // room for a name and a note under it
    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.45), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            // The chosen world and track run behind; the choosing happens in one panel along the bottom, a page at a time
            VStack(spacing: 0) {
                HStack(spacing: 14) { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }; Text("Free race").font(.round(c ? 30 : 40, .black)).tracking(-1).foregroundStyle(.white).legible(); Spacer() }.padding(.top, c ? 0 : 14)
                Spacer(minLength: 8)
                panel
            }.padding(.horizontal, c ? 18 : 38).padding(.top, c ? 16 : 24).padding(.bottom, c ? 12 : 30).safe(app)
            if app.drawing { DrawView().arrive(.opacity.combined(with: .scale(scale: 0.96))) }
        }
        .onChange(of: typing) { app.typing = typing; if !typing && renaming != nil { finishRename() } }
        .onChange(of: app.drawingChosen?.id) { if renaming != nil { finishRename() } } // moved to another drawing: keep the name typed so far
        .onChange(of: app.freePage) { if renaming != nil { finishRename() } }
        .onChange(of: renaming) { watchClicks(renaming != nil) }
        .onDisappear { watchClicks(false) }
        .confirmationDialog("Delete \u{201C}\(deleting?.name ?? "")\u{201D}?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let x = deleting { app.deleteDrawing(x.id) }; deleting = nil }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { Text("The track and its best laps are gone for good.") }
    }
    private var panel: some View { let p = app.freePage
        return VStack(alignment: .leading, spacing: c ? 10 : 16) {
            steps
            Group { switch p { case .world: worlds; case .track: tracks; case .race: race } }.frame(height: ch).id(p).transition(.opacity.combined(with: .offset(x: 24)))
            footer
        }.foregroundStyle(.white).padding(c ? 14 : 20).frame(maxWidth: c ? .infinity : 980).panel(34).frame(maxWidth: .infinity)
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
    private func strip<V: View>(@ViewBuilder _ v: () -> V) -> some View { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { v() }.padding(.horizontal, 2) }.scrollClipDisabled() }
    private var worlds: some View { strip { ForEach(Theme.all, id: \.id) { w in let open = app.save.worldOpen(w.id)
        card(w.id == app.worldIndex, label: open ? w.name : "\(w.name), locked", dim: !open, { app.freeWorld(w.id) }) { VStack(spacing: 0) {
            Art.image("world-\(w.id)").resizable().interpolation(.high).scaledToFill().frame(width: cw, height: ch - capH).clipped().saturation(open ? 1 : 0.15)
            caption(w.name, open ? nil : "Earn \(w.stars) stars", lock: !open) } } } } }
    private var tracks: some View { let w = app.worldIndex
        return strip {
            card(!app.free.draw, label: "Original track", { app.freeTrack(nil) }) { VStack(spacing: 0) { Art.image("world-\(w)").resizable().interpolation(.high).scaledToFill().frame(width: cw, height: ch - capH).clipped(); caption("Original track", app.theme.name) } }
            ForEach(app.drawings) { d in let fit = app.fit(d.id, w)
                card(app.free.draw && app.free.drawn == d.id, label: d.name, dim: fit != .fits && fit != .checking, { app.freeTrack(d.id) }) { VStack(spacing: 0) { Outline(points: d.points, tint: app.tint).frame(height: ch - capH); caption(d.name, { if case .no = fit { return "Doesn't fit here" }; return d.best(in: w).map { "Best lap \(timeText($0))" } ?? "No laps here yet" }()) } }
            }
            card(false, label: "Draw a new track", { app.openDrawing() }) { VStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 26, weight: .bold)).frame(width: 52, height: 52).background(.white.opacity(0.14), in: .circle); Text("Draw a track").font(.round(14, .bold)) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
    }
    private var race: some View { let f = app.free, focus = app.focusShown
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) { Label("Laps", systemImage: "flag.checkered").font(.round(15, .bold)).opacity(0.85)
                HStack(spacing: 0) { stepper("minus", "Fewer laps", f.laps > FreeRace.lapRange.lowerBound) { app.freeStep(.laps, -1) }
                    Text("\(f.laps)").font(.round(c ? 40 : 48, .black).monospacedDigit()).contentTransition(.numericText(value: Double(f.laps))).frame(maxWidth: .infinity)
                    stepper("plus", "More laps", f.laps < FreeRace.lapRange.upperBound) { app.freeStep(.laps, 1) } }.frame(maxHeight: .infinity)
            }.padding(12).frame(width: c ? 250 : 290).frame(maxHeight: .infinity).background(.white.opacity(focus && app.freeRow == .laps ? 0.16 : 0.07), in: .rect(cornerRadius: 20))
            .accessibilityElement(children: .contain).accessibilityLabel("Laps").accessibilityValue("\(f.laps)")
            VStack(alignment: .leading, spacing: 6) { Label("Rivals", systemImage: "person.3.fill").font(.round(15, .bold)).opacity(0.85)
                HStack(spacing: 6) { ForEach(FreeRace.Rivals.allCases, id: \.rawValue) { r in let on = r == f.rivals
                    Button { if !on { app.freeStep(.rivals, r.rawValue - f.rivals.rawValue) } } label: { VStack(spacing: 6) { Image(systemName: ["person.slash.fill", "tortoise.fill", "figure.run", "hare.fill"][r.rawValue]).font(.system(size: 20, weight: .bold)).frame(height: 24); Text(r.title).font(.round(13, .bold)).lineLimit(1).minimumScaleFactor(0.8) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(on ? AnyShapeStyle(app.tint.opacity(0.85)) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 16)).contentShape(.rect(cornerRadius: 16)) }
                    .buttonStyle(.plain).modifier(HoverLight()).accessibilityAddTraits(on ? .isSelected : []) } }
            }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white.opacity(focus && app.freeRow == .rivals ? 0.16 : 0.07), in: .rect(cornerRadius: 20))
        }
    }
    private func stepper(_ s: String, _ label: String, _ ok: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: s).font(.system(size: 20, weight: .heavy)).frame(width: c ? 52 : 56, height: c ? 52 : 56).background(.white.opacity(0.14), in: .circle).contentShape(.circle) }.buttonStyle(.plain).modifier(HoverLight()).disabled(!ok).opacity(ok ? 1 : 0.35).accessibilityLabel(label)
    }
    /// What's wrong, if anything, then the drawing's own buttons on the track page, then Next or Start.
    private var footer: some View { let p = app.freePage, d = app.drawingChosen, needsDrawing = app.free.draw && d == nil
        return HStack(spacing: 10) {
            if let n = worldNote { Label(n, systemImage: "exclamationmark.circle.fill").font(.round(14, .semibold)).foregroundStyle(Color(hex: 0xFFB3C1)).lineLimit(2) }
            else if p == .track, let d { if renaming == d.id { TextField("Name", text: $naming).textFieldStyle(.plain).font(.round(15, .semibold)).padding(.horizontal, 14).frame(width: 220, height: tap(40)).submitLabel(.done).background(.white.opacity(0.18), in: .capsule).focused($typing).onSubmit { finishRename() }.exitCommand { cancelRename() }
                    .background(GeometryReader { g in Color.clear.onAppear { nameBox = g.frame(in: .global) }.onChange(of: g.frame(in: .global)) { nameBox = $1 } }) }
                else { small("Rename", "pencil") { naming = d.name; renaming = d.id; typing = true }; small("Delete", "trash") { deleting = d } } }
            else { Text(p == .world ? "Pick a world to race in" : p == .track ? "Race the world's own track, or one you drew" : "Then start: nothing is won or lost, it's just for fun").font(.round(14, .medium)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8) }
            Spacer(minLength: 8)
            if p != .race { Button { app.showFreePage(FreePage(rawValue: p.rawValue + 1)!) } label: { Label("Next", systemImage: "arrow.right").labelStyle(TrailingIcon()).font(.round(17, .heavy)).padding(.horizontal, 24).frame(height: tap(48)).background(.white.opacity(0.16), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight()) }
            Button { app.startFree() } label: { Label(needsDrawing ? "Draw a track" : "Start", systemImage: needsDrawing ? "scribble" : "flag.checkered").font(.round(18, .heavy)).padding(.horizontal, 28).frame(height: tap(48)).background(app.tint, in: .capsule)
                .overlay { Capsule().strokeBorder(.white, lineWidth: app.focusShown && app.freeRow == .start ? 3 : 0) }.opacity(blocked ? 0.5 : 1).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight())
                .onContinuousHover { if case .active = $0 { app.point(free: .start) } }
        }.frame(minHeight: tap(48))
    }
    private func small(_ t: String, _ s: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: s).font(.round(14, .bold)).padding(.horizontal, 14).frame(height: tap(40)).background(.white.opacity(0.12), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain).modifier(HoverLight())
    }
    private var blocked: Bool { guard app.free.draw, let d = app.drawingChosen else { return false }; return app.fit(d.id, app.worldIndex) != .fits }
    /// Why the chosen drawing can't be raced in this world, if it can't.
    private var worldNote: String? {
        guard app.free.draw, let d = app.drawingChosen else { return nil }
        switch app.fit(d.id, app.worldIndex) { case .fits: return nil; case .checking: return "Fitting your track to this world…"; case .no(let why): return "Doesn't fit \(app.theme.name): \(why.prefix(1).lowercased() + why.dropFirst())" }
    }
    /// Return or a click elsewhere keeps the new name; Escape puts the old one back.
    private func finishRename() { if let id = renaming { app.renameDrawing(id, naming) }; renaming = nil; typing = false }
    private func cancelRename() { renaming = nil; typing = false }
    /// A click anywhere outside the name box keeps the name, and the click still does what it was for.
    private func watchClicks(_ on: Bool) {
        #if os(macOS)
        if let c = clicks { NSEvent.removeMonitor(c); clicks = nil }
        guard on else { return }
        clicks = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { e in
            let h = e.window?.contentView?.bounds.height ?? 0, p = CGPoint(x: e.locationInWindow.x, y: h - e.locationInWindow.y)
            if !nameBox.insetBy(dx: -4, dy: -4).contains(p) { DispatchQueue.main.async { if renaming != nil { finishRename() } } }
            return e
        }
        #endif // on iPhone and iPad the keyboard's Done button and tapping elsewhere end the typing
    }
}
struct TrailingIcon: LabelStyle { func makeBody(configuration: Configuration) -> some View { HStack(spacing: 8) { configuration.title; configuration.icon } } }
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
                }.foregroundStyle(.white).padding(20).panel(34)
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
            }.foregroundStyle(.white).padding(24).frame(width: side + 48).panel(34)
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
    var body: some View { let laps = o.laps, best = laps.indices.min { laps[$0] < laps[$1] }, drawn = o.spec.free?.draw == true ? app.drawings.first { $0.id == o.spec.free?.drawn } : nil
        ZStack {
            VStack { HStack { IconButton(symbol: "chevron.left", label: "Back") { app.leaveRace() }; Spacer() }.padding(.top, app.compact ? 0 : 14).padding(.leading, app.compact ? 0 : 14); Spacer() }.padding(app.compact ? 16 : 24).safe(app)
            HStack { Spacer()
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) { Text("Lap times").font(.round(38, .black)); Text(drawn.map { "\($0.name) in \(Theme.all[o.spec.world].name)" } ?? Theme.all[o.spec.world].name).font(.round(15, .medium)).opacity(0.75) }
                    VStack(spacing: 6) { ForEach(laps.indices, id: \.self) { i in
                        HStack { Text("Lap \(i + 1)"); if i == best && laps.count > 1 { Label("Best", systemImage: "sparkles").font(.round(13, .bold)).foregroundStyle(app.tint2) }; Spacer(); Text(timeText(laps[i])).monospacedDigit() }
                            .font(.round(18, .semibold)).padding(.horizontal, 14).frame(height: 40).background(.white.opacity(i == best && laps.count > 1 ? 0.14 : 0.06), in: .rect(cornerRadius: 14)) } }
                    HStack { Text("Total").font(.round(18)); Spacer(); Text(timeText(o.time ?? laps.reduce(0, +))).font(.round(26, .black).monospacedDigit()) }.padding(.horizontal, 14)
                    if drawn != nil && o.isBest { Label("Your best lap on this track here", systemImage: "trophy.fill").font(.round(14, .bold)).foregroundStyle(app.tint2).padding(.horizontal, 14) }
                    HStack(spacing: 12) {
                        Button { app.leaveRace() } label: { Text("Done").font(.round(17, .bold)).frame(maxWidth: .infinity).frame(height: tap(48)).background(.white.opacity(0.14), in: .capsule) }.buttonStyle(.plain)
                        Button { app.playNext() } label: { Label("Race again", systemImage: "arrow.clockwise").font(.round(17, .heavy)).frame(maxWidth: .infinity).frame(height: tap(48)).background(app.tint, in: .capsule) }.buttonStyle(.plain)
                    }
                }.foregroundStyle(.white).padding(24).frame(width: 420).panel(34).padding(.trailing, app.compact ? 18 : 44).safe(app)
            }
        }
    }
}
