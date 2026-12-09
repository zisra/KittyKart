import SwiftUI

/// Free race: pick a world's own track or a made one, the laps and the rivals, and just drive. Nothing is won or lost.
enum FreeRow: Int, CaseIterable { case world, layout, laps, rivals, start }

struct FreeView: View { @Environment(AppModel.self) var app
    @State private var typed = ""
    @State private var problem: String?
    @FocusState private var typing: Bool
    var body: some View { let f = app.free, t = app.theme
        ZStack {
            LinearGradient(stops: [.init(color: Color(hex: 0x140F2C).opacity(0.5), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.55), .init(color: Color(hex: 0x140F2C).opacity(0.6), location: 1)], startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack { IconButton(symbol: "chevron.left", label: "Back") { app.go(.home) }.padding(.top, 14); Spacer() }.padding(.top, app.topInset)
                Spacer(minLength: 12)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Free race").font(.round(64, .black)).tracking(-1.5).lineLimit(1).minimumScaleFactor(0.7)
                        Text(f.made ? "A new track in \(t.name)" : t.name).font(.round(20, .semibold)).opacity(0.85).contentTransition(.opacity)
                    }.foregroundStyle(.white).legible().frame(maxWidth: 480, alignment: .leading)
                    Spacer(minLength: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        row(.world, "World", "globe.europe.africa.fill", t.name) { app.freeStep(.world, -1) } next: { app.freeStep(.world, 1) }
                        row(.layout, "Track", "point.topleft.down.to.point.bottomright.curvepath.fill", f.made ? "New track" : "The world's own") { app.freeStep(.layout, -1) } next: { app.freeStep(.layout, 1) }
                        if f.made { codeLine }
                        row(.laps, "Laps", "flag.checkered", "\(f.laps)") { app.freeStep(.laps, -1) } next: { app.freeStep(.laps, 1) }
                        row(.rivals, "Rivals", "person.3.fill", f.rivals.title) { app.freeStep(.rivals, -1) } next: { app.freeStep(.rivals, 1) }
                        Button { app.startFree() } label: { Label("Start", systemImage: "arrow.right").font(.round(18, .heavy)).frame(maxWidth: .infinity).frame(height: 50)
                            .background(app.freeIndex == FreeRow.start.rawValue ? app.tint : .white.opacity(0.14), in: .capsule) }.buttonStyle(.plain).padding(.top, 10)
                            .onContinuousHover { if case .active = $0 { app.point(free: FreeRow.start.rawValue) } }
                    }.font(.round(16, .semibold)).foregroundStyle(.white).padding(16).frame(width: 430).panel(30)
                }
                Spacer().frame(height: 28)
            }.padding(.horizontal, 44).padding(.bottom, 20)
        }.onChange(of: typing) { app.typing = typing }.onChange(of: app.free.code) { typed = ""; problem = nil }
    }
    /// The made track's code, a button for another, and a box to type one in.
    private var codeLine: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(app.free.code ?? "…").font(.round(17, .heavy)).textSelection(.enabled).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.opacity)
                Spacer(minLength: 6)
                Button { app.newCode() } label: { Label("Another", systemImage: "dice.fill").font(.round(14, .bold)).padding(.horizontal, 12).frame(height: 32).background(.white.opacity(0.16), in: .capsule) }.buttonStyle(.plain)
            }
            TextField("Type a track code", text: $typed).textFieldStyle(.plain).font(.round(15, .medium)).padding(.horizontal, 12).frame(height: 34).background(.white.opacity(typing ? 0.2 : 0.1), in: .capsule)
                .focused($typing).onSubmit { problem = app.useCode(typed); if problem == nil { typing = false } }
            if let problem { Text(problem).font(.round(12, .medium)).opacity(0.8) }
        }.padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.06), in: .rect(cornerRadius: 16))
    }
    private func row(_ r: FreeRow, _ title: String, _ symbol: String, _ value: String, previous: @escaping () -> Void, next: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).frame(width: 24); Text(title); Spacer(minLength: 8)
            IconButton(symbol: "chevron.left", label: "Previous \(title.lowercased())", action: previous)
            Text(value).frame(width: 132).lineLimit(1).minimumScaleFactor(0.75).contentTransition(.opacity)
            IconButton(symbol: "chevron.right", label: "Next \(title.lowercased())", action: next)
        }.padding(.horizontal, 12).frame(minHeight: 52).contentShape(.rect)
        .background(.white.opacity(app.freeIndex == r.rawValue ? 0.14 : 0), in: .rect(cornerRadius: 18))
        .onContinuousHover { if case .active = $0 { app.point(free: r.rawValue) } }.accessibilityElement(children: .contain).accessibilityLabel(title).accessibilityValue(value)
    }
}

/// After a free race: each lap's time, the best one marked, and the whole race.
struct FreeResultsView: View { let o: Outcome; @Environment(AppModel.self) var app
    var body: some View { let laps = o.laps, best = laps.indices.min { laps[$0] < laps[$1] }
        ZStack {
            VStack { HStack { IconButton(symbol: "chevron.left", label: "Back") { app.leaveRace() }.padding(.top, 14).padding(.leading, 14); Spacer() }; Spacer() }.padding(24).padding(.top, app.topInset)
            HStack { Spacer()
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) { Text("Lap times").font(.round(38, .black)); Text(o.spec.free?.made == true ? o.spec.free?.code ?? "" : Theme.all[o.spec.world].name).font(.round(15, .medium)).opacity(0.75) }
                    VStack(spacing: 6) { ForEach(laps.indices, id: \.self) { i in
                        HStack { Text("Lap \(i + 1)"); if i == best && laps.count > 1 { Label("Best", systemImage: "sparkles").font(.round(13, .bold)).foregroundStyle(app.tint2) }; Spacer(); Text(timeText(laps[i])).monospacedDigit() }
                            .font(.round(18, .semibold)).padding(.horizontal, 14).frame(height: 40).background(.white.opacity(i == best && laps.count > 1 ? 0.14 : 0.06), in: .rect(cornerRadius: 14)) } }
                    HStack { Text("Total").font(.round(18)); Spacer(); Text(timeText(o.time ?? laps.reduce(0, +))).font(.round(26, .black).monospacedDigit()) }.padding(.horizontal, 14)
                    HStack(spacing: 12) {
                        Button { app.leaveRace() } label: { Text("Done").font(.round(17, .bold)).frame(maxWidth: .infinity).frame(height: 48).background(.white.opacity(0.14), in: .capsule) }.buttonStyle(.plain)
                        Button { app.playNext() } label: { Label("Race again", systemImage: "arrow.clockwise").font(.round(17, .heavy)).frame(maxWidth: .infinity).frame(height: 48).background(app.tint, in: .capsule) }.buttonStyle(.plain)
                    }
                }.foregroundStyle(.white).padding(24).frame(width: 420).panel(34).padding(.trailing, 44)
            }
        }
    }
}
