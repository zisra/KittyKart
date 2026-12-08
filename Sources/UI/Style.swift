import SwiftUI

extension Color { init(hex: Int) { self.init(nsColor: rgb(hex)) } }
extension Font { static func round(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: s, weight: w, design: .rounded) } }

enum Art {
    private static var cache: [String: NSImage] = [:]
    static func image(_ name: String) -> Image {
        if let i = cache[name] { return Image(nsImage: i) }
        let i = ["png", "jpg"].lazy.compactMap { Bundle.main.url(forResource: name, withExtension: $0) }.compactMap { NSImage(contentsOf: $0) }.first ?? NSImage(size: NSSize(width: 8, height: 8)); cache[name] = i; return Image(nsImage: i)
    }
}
struct Portrait: View { let id: Int, size: CGFloat; var ring: Color? = nil
    var body: some View { Art.image("racer-\(id)").resizable().interpolation(.high).scaledToFill().frame(width: size, height: size)
        .background(LinearGradient(colors: [Color(hex: Paint.all[Racer.all[id].paint].body).mix(with: .white, by: 0.45), Color(hex: Paint.all[Racer.all[id].paint].body)], startPoint: .top, endPoint: .bottom)).clipShape(.circle).overlay { Circle().strokeBorder(ring ?? .white.opacity(0.5), lineWidth: ring == nil ? 1 : max(2, size*0.06)) } } }
struct CoinIcon: View { var size: CGFloat = 22; var body: some View { Art.image("coin").resizable().interpolation(.high).scaledToFit().frame(width: size, height: size) } }

struct StarRow: View { let filled: Int; var size: CGFloat = 16
    var body: some View { HStack(spacing: size*0.16) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: size, weight: .bold)).foregroundStyle(i < filled ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF0A0), Color(hex: 0xFFB52E)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(.white.opacity(0.22))).shadow(color: i < filled ? Color(hex: 0xFFB52E).opacity(0.6) : .clear, radius: size*0.25) } } .accessibilityElement().accessibilityLabel("\(filled) of 3 stars") } }

struct Keycap: View { let label: String; init(_ l: String) { label = l }
    var body: some View { Text(label).font(.round(12, .semibold)).foregroundStyle(.white).padding(.horizontal, 8).frame(minWidth: 26, minHeight: 24).background(.white.opacity(0.16), in: .rect(cornerRadius: 7)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.35), lineWidth: 1) } } }

struct Shake: GeometryEffect { var n: CGFloat; var animatableData: CGFloat { get { n } set { n = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: sin(n * .pi*5)*7, y: 0)) } }

/// Glass row used by every menu. The selected one takes the world's colour and leans forward.
struct MenuButton: View { let title: String, symbol: String, selected: Bool, tint: Color; var width: CGFloat = 270; let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) { HStack(spacing: 14) { Image(systemName: symbol).font(.system(size: 18, weight: .bold)).frame(width: 26).symbolEffect(.bounce, value: selected); Text(title).font(.round(20)); Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .heavy)).opacity(selected ? 0.9 : 0).offset(x: selected ? 0 : -8) }
            .foregroundStyle(.white).padding(.horizontal, 20).frame(width: width, height: 58).contentShape(.capsule) }
        .buttonStyle(.plain).glassEffect(selected ? .regular.tint(tint.opacity(0.75)).interactive() : .regular.interactive(), in: .capsule)
        .scaleEffect(hover ? 1.03 : 1).offset(x: selected ? 10 : 0).onHover { hover = $0 }.animation(.spring(duration: 0.35, bounce: 0.4), value: selected).animation(.spring(duration: 0.3), value: hover)
    } }
struct IconButton: View { let symbol: String, label: String, action: () -> Void
    var body: some View { Button(action: action) { Image(systemName: symbol).font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(width: 42, height: 42).contentShape(.circle) }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).help(label).accessibilityLabel(label) } }

struct Wallet: View { @Environment(AppModel.self) var app
    var body: some View { GlassEffectContainer(spacing: 10) { HStack(spacing: 10) {
        HStack(spacing: 7) { Image(systemName: "star.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(Color(hex: 0xFFD25E)); HStack(spacing: 5) { Text("\(app.save.totalStars)").contentTransition(.numericText()); Text("/ 45").opacity(0.6) } }.padding(.horizontal, 16).frame(height: 42).glassEffect(.regular, in: .capsule)
        HStack(spacing: 7) { CoinIcon(size: 22); Text("\(app.save.coins)").contentTransition(.numericText(value: Double(app.save.coins))) }.padding(.horizontal, 16).frame(height: 42).glassEffect(.regular, in: .capsule).modifier(Shake(n: CGFloat(app.refused)))
    }.font(.round(17).monospacedDigit()).foregroundStyle(.white) } } }

extension View {
    func legible() -> some View { shadow(color: .black.opacity(0.35), radius: 10, y: 3) }
    func panel(_ r: CGFloat = 30) -> some View { glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.38)), in: .rect(cornerRadius: r)) }
}
