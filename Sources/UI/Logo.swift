#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftUI

/// The home screen logo. Drawn from letter outlines so both words lock together into one solid, leaning shape:
/// thick plum outline, chunky edge in the player's colour, a ribbon bow on the I and a chequered stripe through KART.
struct Logo: View { let tint: Color, tint2: Color; var width: CGFloat = 400
    private static let ink = Color(red: 0.15, green: 0.07, blue: 0.27)
    private static let art = Outlines()
    /// The art's own empty margin each side, as a share of its width: taken off so the letters line up with what's under them.
    static func margin(_ width: CGFloat) -> CGFloat { width*0.035 }
    /// The width that makes the letters themselves span `w`.
    static func spanning(_ w: CGFloat) -> CGFloat { w/(1 - 0.07) }
    private static let room: CGFloat = 36 // extra canvas for the soft shadow, which would otherwise end in a straight line
    var body: some View { let a = Logo.art, k = width/a.size.width
        Canvas { c, _ in
            c.translateBy(x: Logo.room, y: Logo.room); c.scaleBy(x: k, y: k)
            let all = a.kitty.union(a.bow).union(a.kart), depth: CGFloat = 13
            func slab(_ p: Path, _ col: Color) { for i in stride(from: depth, through: 1, by: -1) { c.fill(p.offsetBy(dx: 0, dy: i), with: .color(col)) } }
            var back = c; back.addFilter(.shadow(color: .black.opacity(0.35), radius: 12, y: 8))
            var body = Path(); for i in stride(from: 0, through: depth, by: depth/2) { body.addPath(all.offsetBy(dx: 0, dy: i)) }
            let t = a.kitty.boundingRect, u = a.kart.boundingRect; body.addPath(a.lean(Path(CGRect(x: max(t.minX, u.minX) + 26, y: t.midY, width: min(t.maxX, u.maxX) - max(t.minX, u.minX) - 52, height: u.minY + u.height*0.3 - t.midY)))) // no gaps between the words
            body.addPath(a.lean(Path(CGRect(x: u.minX + 40, y: u.minY + 20, width: u.width*0.6, height: u.height*0.6))))
            back.drawLayer { l in l.stroke(body, with: .color(tint.mix(with: .white, by: 0.72)), style: .init(lineWidth: 28, lineCap: .round, lineJoin: .round)); l.stroke(body, with: .color(Logo.ink), style: .init(lineWidth: 21, lineCap: .round, lineJoin: .round)); l.fill(body, with: .color(Logo.ink)) }
            // KITTY
            slab(a.kitty, tint.mix(with: Logo.ink, by: 0.22))
            let kb = a.kitty.boundingRect; c.fill(a.kitty, with: .linearGradient(Gradient(colors: [.white, tint.mix(with: .white, by: 0.78)]), startPoint: CGPoint(x: 0, y: kb.minY), endPoint: CGPoint(x: 0, y: kb.maxY)))
            // The bow, outlined so it sits in front of the letters
            let deep = tint.mix(with: Logo.ink, by: 0.3); c.stroke(a.bow, with: .color(Logo.ink), style: .init(lineWidth: 13, lineJoin: .round)); for i in stride(from: CGFloat(6), through: 1, by: -1) { c.stroke(a.bow.offsetBy(dx: 0, dy: i), with: .color(Logo.ink), style: .init(lineWidth: 11, lineJoin: .round)) }
            for i in stride(from: CGFloat(6), through: 1, by: -1) { c.fill(a.bow.offsetBy(dx: 0, dy: i), with: .color(deep)) }
            let r = a.bow.boundingRect; c.fill(a.bow, with: .linearGradient(Gradient(colors: [tint.mix(with: .white, by: 0.3), tint]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
            c.stroke(a.folds, with: .color(deep), style: .init(lineWidth: 4.5, lineCap: .round)); c.fill(a.knot, with: .color(tint.mix(with: .white, by: 0.45))); c.stroke(a.knot, with: .color(deep), lineWidth: 3.5)
            // KART
            slab(a.kart, tint.mix(with: Logo.ink, by: 0.5))
            let b = a.kart.boundingRect; c.fill(a.kart, with: .linearGradient(Gradient(colors: [tint2.mix(with: .white, by: 0.25), tint]), startPoint: CGPoint(x: 0, y: b.minY), endPoint: CGPoint(x: 0, y: b.maxY)))
            var inside = c; inside.clip(to: a.kart); let q = b.height*0.105, y0 = b.maxY - q*3.1
            inside.fill(a.lean(Path(CGRect(x: b.minX - 60, y: y0, width: b.width + 120, height: q*2))), with: .color(.white))
            for r in 0..<2 { for i in stride(from: r, to: 80, by: 2) { inside.fill(a.lean(Path(CGRect(x: b.minX - 60 + CGFloat(i)*q, y: y0 + CGFloat(r)*q, width: q, height: q))), with: .color(Logo.ink)) } }
        }.frame(width: width + Logo.room*2, height: a.size.height*k + Logo.room*2).padding(-Logo.room).allowsHitTesting(false).accessibilityElement().accessibilityLabel("Kitty Kart").accessibilityAddTraits(.isHeader)
    }
    /// Outlines, built once.
    final class Outlines {
        var kitty = Path(), kart = Path(), bow = Path(), folds = Path(), knot = Path(), size = CGSize.zero
        private let slant: CGFloat = 0.16, tilt: CGFloat = -0.055
        func lean(_ p: Path) -> Path { let b = kartAxis; return p.applying(CGAffineTransform(a: 1, b: 0, c: -slant, d: 1, tx: slant*b.y, ty: 0)).applying(CGAffineTransform(translationX: b.x, y: b.y).rotated(by: tilt).translatedBy(x: -b.x, y: -b.y)) }
        private var kartAxis = CGPoint.zero
        private func word(_ s: String, cap: CGFloat, gap: CGFloat, fat: CGFloat) -> (CGPath, [CGRect]) {
            let d = NSFont.systemFont(ofSize: 100, weight: .black).fontDescriptor.withDesign(.rounded)!
            #if os(macOS)
            let f0 = NSFont(descriptor: d, size: 100)!, f = NSFont(descriptor: d, size: 100*cap/f0.capHeight)! as CTFont
            #else
            let f0 = NSFont(descriptor: d, size: 100), f = NSFont(descriptor: d, size: 100*cap/f0.capHeight) as CTFont
            #endif
            var x: CGFloat = 0, out: CGPath = CGMutablePath(), boxes: [CGRect] = []
            for u in s.utf16 { var ch = u, g = CGGlyph(); CTFontGetGlyphsForCharacters(f, &ch, &g, 1); var flip = CGAffineTransform(scaleX: 1, y: -1); guard let raw = CTFontCreatePathForGlyph(f, g, &flip) else { continue }
                let thick = raw.union(raw.copy(strokingWithWidth: fat, lineCap: .round, lineJoin: .round, miterLimit: 1)), r = thick.boundingBoxOfPath; var move = CGAffineTransform(translationX: x - r.minX, y: 0)
                let p = thick.copy(using: &move)!; out = out.union(p); boxes.append(p.boundingBoxOfPath); x += r.width + gap }
            return (out, boxes)
        }
        init() {
            let cap: CGFloat = 92; let (top, boxes) = word("KITTY", cap: cap, gap: 3, fat: 7), w = top.boundingBoxOfPath.width
            var (low, _) = word("KART", cap: 100, gap: 2, fat: 8); let s = w/low.boundingBoxOfPath.width; var grow = CGAffineTransform(scaleX: s, y: s); low = low.copy(using: &grow)!
            let drop = low.boundingBoxOfPath.height + 17; var down = CGAffineTransform(translationX: -low.boundingBoxOfPath.minX, y: drop - low.boundingBoxOfPath.maxY + top.boundingBoxOfPath.maxY); low = low.copy(using: &down)!
            let i = boxes[1]; var place = CGAffineTransform(translationX: i.midX - 1, y: i.minY - 19).rotated(by: -0.08).scaledBy(x: 94, y: 94); func set(_ p: CGPath) -> CGPath { p.copy(using: &place)! }
            let fold = CGMutablePath(); for x: CGFloat in [-1, 1] { fold.move(to: CGPoint(x: x*0.17, y: -0.04)); fold.addLine(to: CGPoint(x: x*0.33, y: -0.12)); fold.move(to: CGPoint(x: x*0.17, y: 0.05)); fold.addLine(to: CGPoint(x: x*0.3, y: 0.12)) }
            let shear = CGAffineTransform(a: 1, b: 0, c: -slant, d: 1, tx: 0, ty: 0).concatenating(CGAffineTransform(rotationAngle: tilt))
            let parts = [top, low, set(Motif.bow), set(fold), set(Motif.knot)].map { Path($0).applying(shear) }, box = parts[0].boundingRect.union(parts[1].boundingRect).union(parts[2].boundingRect), pad: CGFloat = 20
            let t = CGAffineTransform(translationX: pad - box.minX, y: pad - box.minY); kitty = parts[0].applying(t); kart = parts[1].applying(t); bow = parts[2].applying(t); folds = parts[3].applying(t); knot = parts[4].applying(t)
            size = CGSize(width: box.width + pad*2, height: box.height + pad*2 + 16); kartAxis = CGPoint(x: kart.boundingRect.midX, y: kart.boundingRect.midY)
        }
    }
}
