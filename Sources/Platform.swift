#if os(iOS)
import UIKit
import SwiftUI

// The game was written for the Mac. On iPhone and iPad the same names stand for their UIKit cousins,
// so the shared code reads the same on both. Only what the shared code uses is filled in here.
typealias NSColor = UIColor
typealias NSImage = UIImage
typealias NSFont = UIFont

extension UIColor {
    enum Space { case sRGB }
    /// UIKit's colours are already extended sRGB, so there is nothing to convert.
    func usingColorSpace(_ s: Space) -> UIColor? { self }
    convenience init(srgbRed r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) { self.init(red: r, green: g, blue: b, alpha: a) }
    private var parts: (CGFloat, CGFloat, CGFloat, CGFloat) { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; getRed(&r, green: &g, blue: &b, alpha: &a); return (r, g, b, a) }
    var redComponent: CGFloat { parts.0 }
    var greenComponent: CGFloat { parts.1 }
    var blueComponent: CGFloat { parts.2 }
}

extension UIImage {
    convenience init?(contentsOf url: URL) { self.init(contentsOfFile: url.path) }
    convenience init(cgImage: CGImage, size: CGSize) { self.init(cgImage: cgImage, scale: size.width > 0 ? CGFloat(cgImage.width)/size.width : 1, orientation: .up) }
    convenience init(size: CGSize) { self.init(cgImage: drawImage(max(1, Int(size.width)), max(1, Int(size.height))) { _ in }) }
}

extension Image { init(nsImage i: UIImage) { self.init(uiImage: i) } }
extension Color { init(nsColor c: UIColor) { self.init(uiColor: c) } }
#endif
#if os(iOS)
typealias NSSize = CGSize
typealias NSRect = CGRect
typealias NSPoint = CGPoint
#endif
#if os(iOS)
extension CGColor {
    static let white = CGColor(gray: 1, alpha: 1)
    static let black = CGColor(gray: 0, alpha: 1)
    static let clear = CGColor(gray: 0, alpha: 0)
}
#endif
