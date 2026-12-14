#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftUI

/// The game's two little emblems, shared by the logo, the start arch and the loading screen.
/// Both are drawn around the origin, about one unit wide, with y pointing down.
enum Motif {
    static let bowLoops: [CGPath] = [-1, 1].map { (x: CGFloat) in
        let p = CGMutablePath(); p.move(to: CGPoint(x: x*0.05, y: -0.06))
        p.addCurve(to: CGPoint(x: x*0.43, y: -0.32), control1: CGPoint(x: x*0.16, y: -0.2), control2: CGPoint(x: x*0.3, y: -0.35))
        p.addCurve(to: CGPoint(x: x*0.43, y: 0.32), control1: CGPoint(x: x*0.56, y: -0.28), control2: CGPoint(x: x*0.56, y: 0.28))
        p.addCurve(to: CGPoint(x: x*0.05, y: 0.06), control1: CGPoint(x: x*0.3, y: 0.35), control2: CGPoint(x: x*0.16, y: 0.2)); p.closeSubpath(); return p }
    static let knot = CGPath(roundedRect: CGRect(x: -0.115, y: -0.15, width: 0.23, height: 0.3), cornerWidth: 0.1, cornerHeight: 0.1, transform: nil)
    static let bow = bowLoops[0].union(bowLoops[1]).union(knot)
    /// The bow in one colour, with a thin gap round the knot so it still reads as a bow.
    static let bowIcon = bowLoops[0].union(bowLoops[1]).subtracting(knot.union(knot.copy(strokingWithWidth: 0.08, lineCap: .round, lineJoin: .round, miterLimit: 1))).union(knot)
    static let heart: CGPath = { let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: 0.44))
        p.addCurve(to: CGPoint(x: -0.5, y: -0.12), control1: CGPoint(x: -0.2, y: 0.28), control2: CGPoint(x: -0.5, y: 0.12)); p.addCurve(to: CGPoint(x: 0, y: -0.2), control1: CGPoint(x: -0.5, y: -0.48), control2: CGPoint(x: -0.1, y: -0.5))
        p.addCurve(to: CGPoint(x: 0.5, y: -0.12), control1: CGPoint(x: 0.1, y: -0.5), control2: CGPoint(x: 0.5, y: -0.48)); p.addCurve(to: CGPoint(x: 0, y: 0.44), control1: CGPoint(x: 0.5, y: 0.12), control2: CGPoint(x: 0.2, y: 0.28)); p.closeSubpath(); return p }()
    static func scaled(_ p: CGPath, _ s: CGFloat) -> CGPath { var t = CGAffineTransform(scaleX: s, y: s); return p.copy(using: &t)! }
    /// Points round a shape, for building meshes.
    static func points(_ p: CGPath) -> [CGPoint] { var out: [CGPoint] = []; p.flattened(threshold: 0.004).applyWithBlock { e in if e.pointee.type == .moveToPoint || e.pointee.type == .addLineToPoint { out.append(e.pointee.points[0]) } }; return out }
}
struct BowShape: Shape { func path(in r: CGRect) -> Path { Path(Motif.scaled(Motif.bowIcon, r.width)).offsetBy(dx: r.midX, dy: r.midY) } }
