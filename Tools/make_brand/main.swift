// Writes the app icon, the splash gradient and the logo SVG from Shared/Logo.swift. Run from the project folder:
// mkdir -p build && swiftc Shared/Logo.swift Tools/make_brand/main.swift -o build/brand && build/brand
import AppKit
import SwiftUI

/// Soft light from above fading to black. The noise keeps dark greys from banding.
func gradient(_ w: Int, _ h: Int) -> CGImage {
    var random = SystemRandomNumberGenerator()
    var px = [UInt8](repeating: 0, count: w * h)
    for y in 0..<h {
        for x in 0..<w {
            let dx = (Double(x) / Double(w) - 0.5) * 0.75, dy = Double(y) / Double(h) + 0.06
            let t = max(0, 1 - (dx * dx + dy * dy).squareRoot() / 1.02)
            let v = 62 * t * t * (3 - 2 * t) + Double.random(in: -0.5...0.5, using: &random)
            px[y * w + x] = UInt8(max(0, min(255, v.rounded())))
        }
    }
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w, space: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
                   bitmapInfo: [], provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}

func write(_ image: CGImage, _ path: String) {
    try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

write(gradient(603, 1311), "Moor/Assets.xcassets/SplashGradient.imageset/gradient.png")

let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.draw(gradient(1024, 1024), in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
ctx.translateBy(x: 0, y: 1024)
ctx.scaleBy(x: 1, y: -1)
let side = 1024 / (LogoShape.phi * LogoShape.phi)
ctx.addPath(LogoShape().path(in: CGRect(x: 512 - side / 2, y: 512 - side / 2, width: side, height: side)).cgPath)
ctx.setStrokeColor(.white)
ctx.setLineWidth(19)
ctx.setLineCap(.butt)
ctx.setLineJoin(.round)
ctx.strokePath()
write(ctx.makeImage()!, "Moor/Assets.xcassets/AppIcon.appiconset/icon.png")

var d = ""
LogoShape().path(in: CGRect(x: 6, y: 6, width: 188, height: 188)).forEach {
    switch $0 {
    case .move(let p): d += String(format: "M%.1f %.1f", p.x, p.y)
    case .line(let p): d += String(format: "L%.1f %.1f", p.x, p.y)
    case .curve(let p, let a, let b): d += String(format: "C%.2f %.2f %.2f %.2f %.2f %.2f", a.x, a.y, b.x, b.y, p.x, p.y)
    default: break
    }
}
try! """
<svg xmlns="http://www.w3.org/2000/svg" width="60" height="60" viewBox="0 0 200 200"><path d="\(d)" fill="none" stroke="#fff" stroke-width="9.5" stroke-linejoin="round"/></svg>

""".write(toFile: "Shared/Brand.xcassets/Logo.imageset/logo.svg", atomically: true, encoding: .utf8)
