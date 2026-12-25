import SwiftUI

extension Color { init(hex: Int) { self.init(nsColor: rgb(hex)) } }
extension Font { static func round(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: Device.phone ? max(s, 14) : s, weight: w, design: .rounded) } } // a phone's interface is scaled down, so its smallest text is a little bigger
/// A control's height: as designed on the Mac, and at least a finger's width on a touch screen (a phone's interface is drawn larger, then scaled down).
/// The top bar's one height: Back, the stars, the coins and Pause all sit on a single line at this size.
/// On a phone, scaled down, it's a touch taller; a small control's tap area reaches further than it shows.
let barHeight: CGFloat = Device.phone ? 40 : 38   // slim pills; on a touch screen each still answers a full thumb-sized area round it
func tap(_ h: CGFloat) -> CGFloat { Device.touch ? max(h, Device.phone ? 56 : 44) : h }

enum Art {
    private static var cache: [String: NSImage] = [:]
    static func clear() { cache = [:] }
    /// Whether the pictures made at build time are in the app.
    static var hasPictures: Bool { ["racer-0", "kart-0", "coin"].allSatisfy { Bundle.main.url(forResource: $0, withExtension: "png") != nil } && Bundle.main.url(forResource: "world-0", withExtension: "jpg") != nil }
    /// Found pictures are kept; a miss is not, so art that turns up later (say, the app rebuilt under a running game) still loads.
    /// A picture drawn in each look is named `name~look`; the first look's has the plain name.
    static func image(_ name: String) -> Image {
        let l = Toon.look.id, key = "\(name)~\(l)"; if let i = cache[key] { return Image(nsImage: i) }
        let i = (l == 0 ? [name] : ["\(name)~\(l)", name]).lazy.flatMap { n in ["png", "jpg"].lazy.compactMap { Bundle.main.url(forResource: n, withExtension: $0) } }.compactMap { NSImage(contentsOf: $0) }.first; guard let i else { return Image(nsImage: NSImage(size: NSSize(width: 8, height: 8))) }; cache[key] = i; return Image(nsImage: i)
    }
}
struct Portrait: View { let id: Int, size: CGFloat; var ring: Color? = nil
    var body: some View { Art.image("racer-\(id)").resizable().interpolation(.high).scaledToFill().frame(width: size, height: size)
        .background(LinearGradient(colors: [Color(hex: Paint.all[Racer.all[id].paint].body).mix(with: .white, by: 0.45), Color(hex: Paint.all[Racer.all[id].paint].body)], startPoint: .top, endPoint: .bottom)).clipShape(.circle).overlay { Circle().strokeBorder(ring ?? .white.opacity(0.5), lineWidth: ring == nil ? 1 : max(2, size*0.06)) } } }
struct CoinIcon: View { var size: CGFloat = 22; var body: some View { Art.image("coin").resizable().interpolation(.high).scaledToFit().frame(width: size, height: size) } }

struct StarRow: View { let filled: Int; var size: CGFloat = 16
    var body: some View { HStack(spacing: size*0.16) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: size, weight: .bold)).foregroundStyle(i < filled ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF0A0), Color(hex: 0xFFB52E)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.22))).shadow(color: i < filled ? Color(hex: 0xFFB52E).opacity(0.6) : .clear, radius: size*0.25) } } .accessibilityElement().accessibilityLabel("\(filled) of 3 stars") } }

struct Keycap: View { let label: String, ink: Color; init(_ l: String, ink: Color = .white) { label = l; self.ink = ink }
    var body: some View { Text(label).font(.round(12, .semibold)).foregroundStyle(ink).padding(.horizontal, 8).frame(minWidth: 26, minHeight: 24).background(ink.opacity(0.16), in: .rect(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(ink.opacity(0.35), lineWidth: 1) } } }

/// A side to side wobble each time `n` goes up by one. `on` only scales it, so moving the selection from one row to another never plays it.
struct Shake: GeometryEffect { var n: CGFloat; var on = true; var animatableData: CGFloat { get { n } set { n = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: on ? sin(n * .pi*5)*7 : 0, y: 0)) } }

/// Glass row used by every menu. The selected one takes the world's colour and leans forward.
/// The colour switches at once, so a key press shows on the very next frame. Only the lean is animated.
/// Mouse and keyboard share that one highlight: pointing at a row selects it, so there is no separate hover look.
/// The glass never changes shape or tint. Interactive glass stretches towards the pointer and comes apart from the colour,
/// and changing the tint of glass inside a GlassEffectContainer freezes the slide for a third of a second.
struct MenuButton: View { let title: String, symbol: String, selected: Bool, tint: Color; var width: CGFloat = 270; let point: () -> Void, action: () -> Void; @Environment(\.calm) var calm
    var body: some View {
        Button(action: action) { HStack(spacing: 14) { Image(systemName: symbol).font(.system(size: 18, weight: .bold)).frame(width: 26).symbolEffect(.bounce, value: selected); Text(title).font(.round(20)); Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .heavy)).opacity(selected ? 0.9 : 0) }
            .foregroundStyle(.white).padding(.horizontal, 20).frame(width: width, height: Device.phone ? 56 : 58).background { Capsule().fill(tint.opacity(0.8)).opacity(selected ? 1 : 0) }.animation(nil, value: selected).contentShape(.capsule) }
        .buttonStyle(.plain).glassEffect(.regular, in: .capsule).offset(x: selected && !calm ? 10 : 0)
        .onContinuousHover { if case .active = $0 { point() } }.animation(Motion.of(.spring(duration: 0.18, bounce: 0.25)), value: selected)
    } }
/// A quiet light under the pointer, for controls that are clicked rather than stepped through. It never changes their size.
struct HoverLight: ViewModifier { var dark = false; @State private var on = false
    func body(content: Content) -> some View { content.brightness(on ? (dark ? -0.08 : 0.1) : 0).onHover { on = $0 }.animation(.easeOut(duration: 0.15), value: on) } }
struct IconButton: View { let symbol: String, label: String, action: () -> Void
    // The circle is the bar's height; the tap area around it reaches to a comfortable size without growing it or moving it off the bar's line
    var body: some View { let m = max(0, (tap(barHeight) - barHeight)/2)
        Button(action: action) { Image(systemName: symbol).font(.system(size: Device.phone ? 15 : 14, weight: .bold)).foregroundStyle(.white).frame(width: barHeight, height: barHeight).glassEffect(.regular.interactive(), in: .circle).padding(m).contentShape(.rect) }
            .buttonStyle(.plain).padding(-m).help(label).accessibilityLabel(label) } }

/// The one top bar every screen uses: Back on the left, the stars and coins on the right, at the same place and height everywhere.
/// Screens lay their content out below `Bar.bottom`.
enum Bar {
    /// From the window's top edge to the bar's, inside the safe area.
    static func top(_ c: Bool) -> CGFloat { c ? 16 : 38 }
    /// From the side edges, inside the safe area.
    static func side(_ c: Bool) -> CGFloat { c ? 18 : 38 }
    /// The bar's bottom edge, from the top of the window.
    @MainActor static func bottom(_ app: AppModel) -> CGFloat { top(app.compact) + barHeight + app.topInset + app.edges.top }
}
struct TopBar: View { var back: (() -> Void)? = nil; var title: String? = nil; var pills = true; @Environment(AppModel.self) var app
    var body: some View { let c = app.compact
        HStack(spacing: 14) {
            if let back { IconButton(symbol: "chevron.left", label: "Back", action: back).measured("back") }
            if let title { Text(title).font(.round(c ? 30 : 40, .black)).tracking(-1).foregroundStyle(.white).legible().lineLimit(1) }
            Spacer(minLength: 0)
            if pills { Wallet() }
        }.frame(height: barHeight).padding(.horizontal, Bar.side(c)).padding(.top, Bar.top(c)).safe(app, bottom: false).frame(maxHeight: .infinity, alignment: .top)
    }
}
struct Wallet: View { @Environment(AppModel.self) var app
    var body: some View { GlassEffectContainer(spacing: 10) { HStack(spacing: 10) {
        HStack(spacing: 7) { Image(systemName: "star.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Color(hex: 0xFFD25E)); HStack(spacing: 4) { Text("\(app.save.totalStars)").contentTransition(.numericText()); Text("/ 45").opacity(0.6) } }.padding(.horizontal, 13).frame(height: barHeight).glassEffect(.regular, in: .capsule)
        HStack(spacing: 6) { CoinIcon(size: 18); if app.sandbox { Image(systemName: "infinity") } else { Text("\(app.save.coins)").contentTransition(.numericText(value: Double(app.save.coins))) } }.padding(.horizontal, 13).frame(height: barHeight).glassEffect(.regular, in: .capsule).modifier(Shake(n: CGFloat(app.short)))
    }.font(.round(15).monospacedDigit()).foregroundStyle(.white) }.measured("wallet") } }

/// How far a rounded black title's line reaches above its capitals. A panel that opens with a title takes this off its top,
/// so the space above the title's letters matches the panel's other edges instead of looking deeper.
func capRoom(_ size: CGFloat) -> CGFloat {
    let s = Device.phone ? max(size, 14) : size
    #if os(macOS)
    let f = NSFont.systemFont(ofSize: s, weight: .black)
    #else
    let f = UIFont.systemFont(ofSize: s, weight: .black)
    #endif
    return max(0, f.ascender - f.capHeight)
}

extension View {
    /// For a title at the very top of a panel: the empty room above its capitals is taken off, so the panel's margins look even.
    func panelTitle(_ size: CGFloat) -> some View { padding(.top, -capRoom(size)) }
    func legible() -> some View { shadow(color: .black.opacity(0.35), radius: 10, y: 3) }
    func panel(_ r: CGFloat = 30) -> some View { glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.38)), in: .rect(cornerRadius: r)) }
}

/// A panel shown at its natural size, centred on the screen, scaled down only if the screen inside its safe area is too small for it.
struct FitScreen<Content: View>: View { @ViewBuilder let content: Content; @Environment(AppModel.self) var app; @State private var natural = CGSize(width: 1, height: 1)
    var body: some View { GeometryReader { g in let e = app.edges, room = CGSize(width: g.size.width - e.leading - e.trailing - 16, height: g.size.height - 2*max(e.top, e.bottom) - 16), k = min(1, room.width/natural.width, room.height/natural.height) // centred top to bottom on the whole screen, clear of the larger inset at both ends
        content.fixedSize().measured("controls-panel").onGeometryChange(for: CGSize.self) { $0.size } action: { natural = $0 }.scaleEffect(k).frame(width: g.size.width, height: g.size.height).offset(x: (e.leading - e.trailing)/2)
    }.ignoresSafeArea() } }
