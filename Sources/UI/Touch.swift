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

/// How the interface fits a window on iPhone and iPad. It was drawn for a window at least 1100 by 760 (the Mac's smallest);
/// a phone's is drawn 480 high and scaled to fit. Big iPads scale it up, a little, rather than leave it sparse, and any window
/// too small for it at a readable size, a phone or a resized iPad window, gets the phone's layout instead.
enum WindowFit {
    static func of(_ size: CGSize, phone: Bool) -> (scale: CGFloat, compact: Bool) {
        let full = min(size.height/760, size.width/1100)
        if !phone && full >= 0.9 { return (min(1.3, full), false) }
        return (min(phone ? 1 : 1.2, size.height/480, size.width/800), true)
    }
}

/// The touch controls' options. Every field has a default, so a save from before any of them reads as it was.
struct TouchPrefs: Codable, Equatable {
    var tilt = false            // steer by turning the phone like a wheel, not with the left thumb
    var sensitivity = 0.5       // tilt: how far to turn for full lock, 0 gentle to 1 sharp
    var leftHanded = false      // the buttons on the left and the stick on the right
    var size = 1.0              // the buttons' size, 0.85 to 1.25
    var vibration = true        // haptics, where the device has them
}

/// Tilt steering's sums, kept apart from Core Motion so they can be tested anywhere.
enum Tilt {
    /// The phone's turn in its own plane, from gravity in the device's axes, in radians. Nil when it lies too flat to tell.
    static func angle(gx: Double, gy: Double) -> Double? { hypot(gx, gy) > 0.3 ? atan2(gy, gx) : nil }
    /// How far it has turned from the angle that counts as straight, wrapped to a half-turn either way.
    static func turn(_ a: Double, from straight: Double) -> Double { var d = a - straight; while d > .pi { d -= 2 * .pi }; while d < -.pi { d += 2 * .pi }; return d }
    /// Straight is the phone held level, its long edge along the horizon, as a wheel is straight when it's level; whichever way round it's held.
    /// Nothing to set at the start, and nothing that drifts: however you sit or lie, level is level.
    static func level(_ a: Double) -> Double { abs(a) < .pi/2 ? 0 : .pi }
    /// Full lock: 24° at the gentlest, 10° at the sharpest; 17° in the middle.
    static func lock(_ sensitivity: Double) -> Double { (24 - 14*min(1, max(0, sensitivity))) * .pi/180 }
    /// The steer for a turn: a small dead zone, then nearly straight to full lock, so a small turn already steers. `clockwise` is the sign that turns right on this screen.
    /// Left is positive, as the game wants.
    static func steer(turn d: Double, sensitivity: Double, clockwise: Double) -> Float {
        let dead = 1.5 * .pi/180, x = min(1, max(0, (abs(d) - dead)/(lock(sensitivity) - dead)))
        return Float(-clockwise * (d < 0 ? -1 : 1) * pow(x, 1.1))
    }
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
    /// Steering by tilt, so there's no stick; the stick on the right, for the left-handed.
    var tilt = false, left = false

    func spot(_ b: Button) -> Spot { switch b { case .drift: drift; case .boost: boost; case .brake: brake } }

    /// `insets` are the screen's safe edges: top, left, bottom, right.
    static func make(size: CGSize, insets: (top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat), phone: Bool, prefs: TouchPrefs = TouchPrefs()) -> TouchLayout {
        // Left-handed: laid out for the right hand on a mirrored screen, then mirrored back.
        if prefs.leftHanded { var p = prefs; p.leftHanded = false; return make(size: size, insets: (insets.top, insets.right, insets.bottom, insets.left), phone: phone, prefs: p).mirrored() }
        var l = TouchLayout(); l.size = size; l.tilt = prefs.tilt
        let z = CGFloat(min(1.25, max(0.85, prefs.size)))*(phone ? 1 : min(1.25, max(1, min(size.width, size.height)/834)))   // bigger iPads, bigger buttons: thumbs stay at the edges of a big screen
        let safe = CGRect(x: insets.left, y: insets.top, width: size.width - insets.left - insets.right, height: size.height - insets.top - insets.bottom); l.safe = safe
        // Phones: buttons a thumb's width; iPads are held further out, with more room, so a little bigger and further in from the corner.
        let m: CGFloat = phone ? 16 : 30, d: CGFloat = (phone ? 44 : 52)*z, b: CGFloat = (phone ? 36 : 42)*z, k: CGFloat = (phone ? 29 : 32)*z
        l.reach = phone ? 18 : 22; l.steerRadius = (phone ? 56 : 66)*z
        let dc = CGPoint(x: safe.maxX - m - d, y: safe.maxY - m - d - (phone ? 0 : 18))
        func around(_ r: CGFloat, _ degrees: CGFloat) -> CGPoint { let a = degrees * .pi/180; return CGPoint(x: dc.x + cos(a)*r, y: dc.y - sin(a)*r) }
        l.drift = Spot(center: dc, radius: d)
        l.boost = Spot(center: around(d + b + 12, 122), radius: b)   // up and in from drift: the thumb rolls onto it
        l.brake = Spot(center: around(d + k + 16, 188), radius: k)   // straight in from drift, a little lower
        // The top strip is the HUD's: place, pause and time. The left half under it steers.
        let top = safe.minY + (phone ? 72 : 100)
        l.steerZone = CGRect(x: 0, y: top, width: size.width*0.5, height: size.height - top)
        l.steerRest = CGPoint(x: safe.minX + m + l.steerRadius + 18, y: safe.maxY - m - l.steerRadius - (phone ? 4 : 18))
        if prefs.tilt { // no stick, so the buttons share the thumbs: drift stays under the right one, boost and brake go to the left
            l.steerZone = .zero
            let bc = CGPoint(x: safe.minX + m + b + 8, y: dc.y + d - b)
            l.boost = Spot(center: bc, radius: b + 6*z)
            l.brake = Spot(center: CGPoint(x: bc.x + 10*z, y: bc.y - b - k - 20*z), radius: k)
        }
        return l
    }
    /// The same layout, left for right.
    func mirrored() -> TouchLayout { var l = self; let w = size.width
        func f(_ s: Spot) -> Spot { Spot(center: CGPoint(x: w - s.center.x, y: s.center.y), radius: s.radius) }
        l.drift = f(drift); l.boost = f(boost); l.brake = f(brake); l.steerRest.x = w - steerRest.x; l.left = !left
        l.steerZone = steerZone == .zero ? .zero : CGRect(x: w - steerZone.maxX, y: steerZone.minY, width: steerZone.width, height: steerZone.height)
        l.safe = CGRect(x: w - safe.maxX, y: safe.minY, width: safe.width, height: safe.height); return l }
    /// The button a thumb at `p` means: the nearest one it's on or close to.
    func button(at p: CGPoint) -> Button? {
        guard tilt || (left ? p.x < size.width*0.5 : p.x > size.width*0.5) else { return nil }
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
    /// Tilt steering's steer, -1 right to 1 left, for the wheel drawn on screen.
    var wheel: Double = 0
}

/// The race's touch controls, drawn over the world: the stick where the left thumb is, and drift, boost and brake on the right.
/// The boost button's ring is the tank and the drift button's ring is the drift charging, so the speed dial isn't needed.
struct TouchControlsView: View { @Environment(AppModel.self) var app
    var body: some View { let t = app.touch, s = t.scale, l = t.layout, h = app.hud
        ZStack(alignment: .topLeading) {
            if l.tilt { wheel(t, l, s) } else { stick(t, s) }
            button(.brake, l.brake, s, symbol: "chevron.down", label: "Brake") { EmptyView() }
            button(.boost, l.boost, s, symbol: "flame.fill", label: "Boost") {
                TankRing(tank: h.tank, boosting: h.boosting, paused: h.tankPaused, width: 6/s).padding(3/s) }
            button(.drift, l.drift, s, symbol: "sparkles", label: "Drift") {
                if h.charge > 0 { TimelineView(.animation(paused: h.charge >= 1 && h.chargeFrom >= 1)) { tl in let x = h.chargeShown(at: tl.date)
                    Circle().trim(from: 0, to: CGFloat(x)).stroke(Gauge.charged(x), style: .init(lineWidth: 6/s, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3/s) } } }
            if app.hints { // the first seconds of a race: what each control does, beside it
                if l.tilt { caption("Turn to steer", at: CGPoint(x: l.size.width/2, y: l.safe.maxY - 78), s) }
                else { caption("Slide to steer", at: CGPoint(x: l.steerRest.x, y: l.steerRest.y - l.steerRadius - 24), s) }
                caption("Hold to drift", at: CGPoint(x: l.drift.center.x, y: l.drift.center.y - l.drift.radius - 20), s)
                if l.tilt { caption("Boost", at: CGPoint(x: l.boost.center.x, y: l.boost.center.y + l.boost.radius + 18), s) }
                else { caption("Boost", at: CGPoint(x: l.boost.center.x + (l.left ? 1 : -1)*(l.boost.radius + 40), y: l.boost.center.y), s) }
                caption("Brake", at: CGPoint(x: l.brake.center.x, y: l.brake.center.y - l.brake.radius - 20), s)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).allowsHitTesting(false).animation(.easeOut(duration: 0.3), value: app.hints)
    }
    private func caption(_ t: String, at p: CGPoint, _ s: CGFloat) -> some View {
        Text(t).font(.system(size: 13/s, weight: .bold, design: .rounded)).foregroundStyle(.white).padding(.horizontal, 10/s).frame(height: 26/s).glassEffect(.regular.tint(Color(hex: 0x1C1638).opacity(0.4)), in: .capsule).fixedSize().position(x: p.x/s, y: p.y/s).transition(.opacity)
    }
    /// Tilt steering: a small wheel low in the middle, turned as far as the kart is steering, so the phone's angle can be read at a glance.
    private func wheel(_ t: TouchState, _ l: TouchLayout, _ s: CGFloat) -> some View {
        Image(systemName: "steeringwheel").font(.system(size: 30/s, weight: .semibold)).foregroundStyle(.white.opacity(0.85)).frame(width: 54/s, height: 54/s)
            .glassEffect(.regular, in: .circle).rotationEffect(.degrees(-t.wheel*90)).position(x: l.size.width/2/s, y: (l.safe.maxY - 34)/s).accessibilityHidden(true)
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
    /// For a panel centred top to bottom: the same room above and below, the larger of the two insets, so the home indicator or the title bar never pushes it off centre.
    func safeEven(_ app: AppModel) -> some View { let v = max(app.topInset + app.edges.top, app.edges.bottom)
        return padding(.vertical, v).padding(.leading, app.edges.leading).padding(.trailing, app.edges.trailing)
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
