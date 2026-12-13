import SwiftUI

/// Free race: pick a world's original track or one you drew, the laps and the rivals, and just drive. Nothing is won or lost.
enum FreeRow: Int, CaseIterable { case world, layout, drawing, laps, rivals, start }

struct FreeView: View { @Environment(AppModel.self) var app
    @State private var naming = ""
    @State private var renaming: UUID?   // the drawing whose name is being typed
    @State private var nameBox = CGRect.zero   // where the name box is, in the window
    @State private var clicks: Any?   // watches for a click outside the name box
    @State private var deleting: DrawnTrack?
    @FocusState private var typing: Bool
    var body: some View { let f = app.free, t = app.theme, d = app.drawingChosen
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.55), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            if app.compact { compact(f, t, d) } else {
            VStack(spacing: 0) {
                HStack { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.padding(.top, 14); Spacer() }.padding(.top, app.topInset)
                Spacer(minLength: 12)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Free race").font(.round(64, .black)).tracking(-1.5).lineLimit(1).minimumScaleFactor(0.7)
                        Text(f.draw ? d.map { "\($0.name) in \(t.name)" } ?? "Draw a track to race it" : t.name).font(.round(20, .semibold)).opacity(0.85).contentTransition(.opacity)
                    }.foregroundStyle(.white).legible().frame(maxWidth: 480, alignment: .leading)
                    Spacer(minLength: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        row(.world, "World", "globe.europe.africa.fill", t.name, note: worldNote)
                        row(.layout, "Track", "point.topleft.down.to.point.bottomright.curvepath.fill", f.draw ? "Draw" : "Original track")
                        if f.draw { drawingRow }
                        row(.laps, "Laps", "flag.checkered", "\(f.laps)")
                        row(.rivals, "Rivals", "person.3.fill", f.rivals.title)
                        start.padding(.top, 10)
                    }.font(.round(16, .semibold)).foregroundStyle(.white).padding(16).frame(width: 450).panel(30)
                }
                Spacer().frame(height: 28)
            }.padding(24).padding(.horizontal, 14).safe(app) // the same as the worlds screen, so Back sits clear of the window buttons
            }
            if app.drawing { DrawView().arrive(.opacity.combined(with: .scale(scale: 0.96))) }
        }
        .onChange(of: typing) { app.typing = typing; if !typing && renaming != nil { finishRename() } }
        .onChange(of: app.drawingChosen?.id) { if renaming != nil { finishRename() } } // moved to another drawing: keep the name typed so far
        .onChange(of: renaming) { watchClicks(renaming != nil) }
        .onDisappear { watchClicks(false) }
        .confirmationDialog("Delete \u{201C}\(deleting?.name ?? "")\u{201D}?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let x = deleting { app.deleteDrawing(x.id) }; deleting = nil }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { Text("The track and its best laps are gone for good.") }
    }
    private var start: some View { let f = app.free, d = app.drawingChosen
        return Button { app.startFree() } label: { Label(f.draw && d == nil ? "Draw a track" : "Start", systemImage: f.draw && d == nil ? "scribble" : "arrow.right").font(.round(18, .heavy)).frame(maxWidth: .infinity).frame(height: tap(50))
            .background(app.freeRow == .start ? app.tint : .white.opacity(0.14), in: .capsule).opacity(blocked ? 0.5 : 1).contentShape(.capsule) }.buttonStyle(.plain)
            .onContinuousHover { if case .active = $0 { app.point(free: .start) } }
    }
    /// A phone: the name goes up beside Back, and the choices sit in two columns along the bottom.
    private func compact(_ f: FreeRace, _ t: Theme, _ d: DrawnTrack?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }
                VStack(alignment: .leading, spacing: 0) { Text("Free race").font(.round(36, .black)).tracking(-1); Text(f.draw ? d.map { "\($0.name) in \(t.name)" } ?? "Draw a track to race it" : t.name).font(.round(15, .semibold)).opacity(0.85).contentTransition(.opacity) }.foregroundStyle(.white).legible(); Spacer() }
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) { row(.world, "World", "globe.europe.africa.fill", t.name, note: worldNote); row(.layout, "Track", "point.topleft.down.to.point.bottomright.curvepath.fill", f.draw ? "Draw" : "Original track"); if f.draw { drawingRow } }
                VStack(alignment: .leading, spacing: 2) { row(.laps, "Laps", "flag.checkered", "\(f.laps)"); row(.rivals, "Rivals", "person.3.fill", f.rivals.title); start.padding(.top, 6) }.frame(width: 420)
            }.font(.round(16, .semibold)).foregroundStyle(.white).padding(12).panel(30)
        }.padding(.horizontal, 18).padding(.vertical, 14).safe(app)
    }
    private var blocked: Bool { guard app.free.draw, let d = app.drawingChosen else { return false }; return app.fit(d.id, app.worldIndex) != .fits }
    /// Why the chosen drawing can't be raced in this world, if it can't.
    private var worldNote: String? {
        guard app.free.draw, let d = app.drawingChosen else { return nil }
        switch app.fit(d.id, app.worldIndex) { case .fits: return nil; case .checking: return "Fitting your track to this world…"; case .no(let why): return "Doesn't fit here: \(why.prefix(1).lowercased() + why.dropFirst())" }
    }
    /// Which drawing: your saved ones, then "New drawing". Rename with the pencil, delete with the bin.
    private var drawingRow: some View { let d = app.drawingChosen
        return row(.drawing, "Drawing", "scribble.variable", d?.name ?? "New drawing…", note: d.map { x in x.best(in: app.worldIndex).map { "Best lap here \(timeText($0))" } ?? "No laps here yet" } ?? "Press to draw one", extra: {
            if let d {
                if renaming == d.id { TextField("Name", text: $naming).textFieldStyle(.plain).font(.round(15, .semibold)).padding(.horizontal, 10).frame(width: 170, height: Device.touch ? 44 : 32).submitLabel(.done).background(.white.opacity(0.18), in: .capsule).focused($typing).onSubmit { finishRename() }.exitCommand { cancelRename() }
                    .background(GeometryReader { g in Color.clear.onAppear { nameBox = g.frame(in: .global) }.onChange(of: g.frame(in: .global)) { nameBox = $1 } }) }
                else { HStack(spacing: 6) {
                    IconButton(symbol: "pencil", label: "Rename \(d.name)") { naming = d.name; renaming = d.id; typing = true }
                    IconButton(symbol: "trash", label: "Delete \(d.name)") { deleting = d }
                    IconButton(symbol: "plus", label: "Draw a new track") { app.openDrawing() } } }
            }
        })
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
        #endif // on iPhone and iPad the keyboard's Done button and tapping another row end the typing
    }
    private func row(_ r: FreeRow, _ title: String, _ symbol: String, _ value: String, note: String? = nil, @ViewBuilder extra: () -> some View = { EmptyView() }) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 24); Text(title).lineLimit(1).fixedSize(); Spacer(minLength: 8)
                IconButton(symbol: "chevron.left", label: "Previous \(title.lowercased())") { app.freeStep(r, -1) }
                Text(value).frame(width: app.compact ? 118 : 138).lineLimit(1).minimumScaleFactor(0.75).contentTransition(.opacity).opacity(r == .world && blocked ? 0.5 : 1)
                IconButton(symbol: "chevron.right", label: "Next \(title.lowercased())") { app.freeStep(r, 1) }
            }
            if let note { HStack(spacing: 8) { Text(note).font(.round(12, .medium)).opacity(0.75).lineLimit(2).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); extra() }.padding(.leading, 36) }
        }.padding(.horizontal, 12).padding(.vertical, app.compact ? 1 : 6).frame(minHeight: 52).contentShape(.rect)
        .background(.white.opacity(app.freeRow == r ? 0.14 : 0), in: .rect(cornerRadius: 18))
        .onContinuousHover { if case .active = $0 { app.point(free: r) } }.onTapGesture { if r == .drawing && app.free.drawn == nil { app.openDrawing() } }
        .accessibilityElement(children: .contain).accessibilityLabel(title).accessibilityValue(value)
    }
}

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
            VStack { HStack { IconButton(symbol: "chevron.left", label: "Back") { app.leaveRace() }.padding(.top, app.compact ? 0 : 14).padding(.leading, app.compact ? 0 : 14); Spacer() }; Spacer() }.padding(app.compact ? 16 : 24).safe(app)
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
