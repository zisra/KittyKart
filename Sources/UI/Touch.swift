import SwiftUI
#if os(iOS)
import UIKit
#endif

/// What kind of screen the game is on. The Mac is never touch.
enum Device {
    #if os(iOS)
    static let touch = true
    static let phone = UIDevice.current.userInterfaceIdiom == .phone
    #else
    static let touch = false
    static let phone = false
    #endif
}

/// Where the race's touch controls sit, in the screen's own points. Worked out once per screen size,
/// so the buttons drawn and the places that answer a thumb are always the same.
struct TouchLayout: Equatable {
    enum Button: CaseIterable { case drift, boost, brake }
    struct Spot: Equatable { var center: CGPoint, radius: CGFloat; var frame: CGRect { CGRect(x: center.x - radius, y: center.y - radius, width: radius*2, height: radius*2) } }
    var size = CGSize.zero
    var drift = Spot(center: .zero, radius: 0), boost = Spot(center: .zero, radius: 0), brake = Spot(center: .zero, radius: 0)
    /// The left thumb steers anywhere in here: the stick starts where it lands.
    var steerZone = CGRect.zero
    var steerRest = CGPoint.zero, steerRadius: CGFloat = 60
    /// How far a thumb can miss a button and still press it.
    var reach: CGFloat = 20
    /// The safe area the controls keep inside.
    var safe = CGRect.zero

    func spot(_ b: Button) -> Spot { switch b { case .drift: drift; case .boost: boost; case .brake: brake } }

    /// `insets` are the screen's safe edges: top, left, bottom, right.
    static func make(size: CGSize, insets: (top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat), phone: Bool) -> TouchLayout {
        var l = TouchLayout(); l.size = size
        let safe = CGRect(x: insets.left, y: insets.top, width: size.width - insets.left - insets.right, height: size.height - insets.top - insets.bottom); l.safe = safe
        // Phones: buttons a thumb's width; iPads are held further out, with more room, so a little bigger and further in from the corner.
        let m: CGFloat = phone ? 16 : 30, d: CGFloat = phone ? 44 : 52, b: CGFloat = phone ? 36 : 42, k: CGFloat = phone ? 29 : 32
        l.reach = phone ? 18 : 22; l.steerRadius = phone ? 56 : 66
        let dc = CGPoint(x: safe.maxX - m - d, y: safe.maxY - m - d - (phone ? 0 : 18))
        func around(_ r: CGFloat, _ degrees: CGFloat) -> CGPoint { let a = degrees * .pi/180; return CGPoint(x: dc.x + cos(a)*r, y: dc.y - sin(a)*r) }
        l.drift = Spot(center: dc, radius: d)
        l.boost = Spot(center: around(d + b + 12, 122), radius: b)   // up and in from drift: the thumb rolls onto it
        l.brake = Spot(center: around(d + k + 16, 188), radius: k)   // straight in from drift, a little lower
        // The top strip is the HUD's: place, pause and time. The left half under it steers.
        let top = safe.minY + (phone ? 72 : 100)
        l.steerZone = CGRect(x: 0, y: top, width: size.width*0.5, height: size.height - top)
        l.steerRest = CGPoint(x: safe.minX + m + l.steerRadius + 18, y: safe.maxY - m - l.steerRadius - (phone ? 4 : 18))
        return l
    }
    /// The button a thumb at `p` means: the nearest one it's on or close to.
    func button(at p: CGPoint) -> Button? {
        guard p.x > size.width*0.5 else { return nil }
        return Button.allCases.map { ($0, hypot(spot($0).center.x - p.x, spot($0).center.y - p.y) - spot($0).radius) }.filter { $0.1 <= reach }.min { $0.1 < $1.1 }?.0
    }
    /// The stick's value for a thumb at `p` that landed at `base`, and where the base is now: it follows a thumb that goes past the edge,
    /// so turning the other way always starts at once. Left is positive, as the game wants. A small dead zone, then gentle near the middle.
    func steer(base: CGPoint, at p: CGPoint) -> (value: Float, base: CGPoint) {
        var b = base, r = steerRadius; let dx = p.x - b.x, dy = p.y - b.y
        if abs(dx) > r { b.x = p.x - (dx > 0 ? r : -r) }
        if abs(dy) > r { b.y = p.y - (dy > 0 ? r : -r) }
        r = max(r, 1); let raw = (p.x - b.x)/r, a = max(0, (abs(raw) - 0.08)/0.92)
        return (Float(-pow(a, 1.2)*(raw < 0 ? -1 : 1)), b)
    }
}

/// What the thumbs are doing, for drawing. Kept in screen points; the drawing divides by the interface's scale.
@Observable final class TouchState {
    var layout = TouchLayout()
    var scale: CGFloat = 1
    var base: CGPoint?
    var knob: CGPoint?
    var down: Set<TouchLayout.Button> = []
}

/// The race's touch controls, drawn over the world: the stick where the left thumb is, and drift, boost and brake on the right.
/// The boost button's ring is the tank and the drift button's ring is the drift charging, so the speed dial isn't needed.
struct TouchControlsView: View { @Environment(AppModel.self) var app
    var body: some View { let t = app.touch, s = t.scale, l = t.layout, h = app.hud
        ZStack(alignment: .topLeading) {
            stick(t, s)
            button(.brake, l.brake, s, symbol: "chevron.down", label: "Brake") { EmptyView() }
            button(.boost, l.boost, s, symbol: "flame.fill", label: "Boost") {
                Circle().trim(from: 0, to: CGFloat(max(0.001, h.tank))).stroke(AngularGradient(colors: [app.tint2, app.tint], center: .center), style: .init(lineWidth: 6/s, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3/s)
                    .shadow(color: app.tint.opacity(h.boosting || h.tank > 0.97 ? 1 : 0), radius: 8).animation(.smooth(duration: 0.3), value: h.tank) }
            button(.drift, l.drift, s, symbol: "sparkles", label: "Drift") {
                if h.charge > 0 { TimelineView(.animation(paused: h.charge >= 1 && h.chargeFrom >= 1)) { tl in let x = h.chargeShown(at: tl.date)
                    Circle().trim(from: 0, to: CGFloat(x)).stroke(Gauge.charged(x), style: .init(lineWidth: 6/s, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3/s) } } }
            if app.hints { // the first seconds of a race: what each control does, beside it
                caption("Slide to steer", at: CGPoint(x: l.steerRest.x, y: l.steerRest.y - l.steerRadius - 24), s)
                caption("Hold to drift", at: CGPoint(x: l.drift.center.x, y: l.drift.center.y - l.drift.radius - 20), s)
                caption("Boost", at: CGPoint(x: l.boost.center.x - l.boost.radius - 40, y: l.boost.center.y), s)
                caption("Brake", at: CGPoint(x: l.brake.center.x, y: l.brake.center.y - l.brake.radius - 20), s)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).allowsHitTesting(false).animation(.easeOut(duration: 0.3), value: app.hints)
    }
    private func caption(_ t: String, at p: CGPoint, _ s: CGFloat) -> some View {
        Text(t).font(.system(size: 13/s, weight: .bold, design: .rounded)).foregroundStyle(.white).padding(.horizontal, 10/s).frame(height: 26/s).glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.4)), in: .capsule).fixedSize().position(x: p.x/s, y: p.y/s).transition(.opacity)
    }
    private func stick(_ t: TouchState, _ s: CGFloat) -> some View { let r = t.layout.steerRadius/s, on = t.base != nil, b = (t.base ?? t.layout.steerRest), k = (t.knob ?? b)
        return ZStack {
            Circle().fill(.white.opacity(on ? 0.1 : 0.05)).overlay { Circle().strokeBorder(.white.opacity(on ? 0.45 : 0.22), lineWidth: 2/s) }.frame(width: r*2, height: r*2).position(x: b.x/s, y: b.y/s)
            HStack(spacing: r*0.9) { Image(systemName: "chevron.left"); Image(systemName: "chevron.right") }.font(.system(size: 15/s, weight: .heavy)).foregroundStyle(.white.opacity(on ? 0.35 : 0.4)).position(x: b.x/s, y: b.y/s)
            Circle().fill(on ? AnyShapeStyle(app.tint.opacity(0.85)) : AnyShapeStyle(.white.opacity(0.18))).overlay { Circle().strokeBorder(.white.opacity(0.8), lineWidth: 2/s) }.frame(width: r*0.9, height: r*0.9).position(x: k.x/s, y: k.y/s)
        }.opacity(on ? 1 : 0.8).accessibilityHidden(true)
    }
    private func button<V: View>(_ b: TouchLayout.Button, _ p: TouchLayout.Spot, _ s: CGFloat, symbol: String, label: String, @ViewBuilder ring: () -> V) -> some View { let on = app.touch.down.contains(b), d = p.radius*2/s
        return ZStack {
            Circle().fill(on ? AnyShapeStyle(app.tint.opacity(0.85)) : AnyShapeStyle(Color(hex: 0x1C1638).opacity(0.28)))
            Circle().strokeBorder(.white.opacity(on ? 0.95 : 0.5), lineWidth: 2/s)
            ring()
            VStack(spacing: 1/s) { Image(systemName: symbol).font(.system(size: d*0.3, weight: .bold)); if b != .brake { Text(label).font(.system(size: max(12, d*0.16), weight: .heavy, design: .rounded)) } }.foregroundStyle(.white)
        }.frame(width: d, height: d).glassEffect(.regular, in: .circle).scaleEffect(on ? 0.93 : 1).animation(.easeOut(duration: 0.08), value: on).position(x: p.center.x/s, y: p.center.y/s).accessibilityHidden(true)
    }
}

extension View {
    /// Keeps a screen's buttons inside the safe area on iPhone and iPad, and clear of the Mac's title bar in full screen.
    func safe(_ app: AppModel, top: Bool = true, bottom: Bool = true) -> some View {
        padding(.top, top ? app.topInset + app.edges.top : 0).padding(.leading, app.edges.leading).padding(.trailing, app.edges.trailing).padding(.bottom, bottom ? app.edges.bottom : 0)
    }
    /// Escape on the Mac, and on an iPad's keyboard.
    @ViewBuilder func exitCommand(_ f: @escaping () -> Void) -> some View {
        #if os(macOS)
        onExitCommand(perform: f)
        #else
        onKeyPress(.escape) { f(); return .handled }
        #endif
    }
    /// A panel made for a big window shrinks to fit a small screen, so nothing is ever cut off. Never grows.
    func fitting(_ room: CGSize, natural: Binding<CGSize>, anchor: UnitPoint = .center) -> some View {
        onGeometryChange(for: CGSize.self) { $0.size } action: { natural.wrappedValue = $0 }
            .scaleEffect(min(1, room.width/max(1, natural.wrappedValue.width), room.height/max(1, natural.wrappedValue.height)), anchor: anchor)
    }
}
