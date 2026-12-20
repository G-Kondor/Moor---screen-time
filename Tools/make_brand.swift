// swift Tools/make_brand.swift   (run from the project folder; writes the app icon and the splash gradient)
import AppKit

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
let s = 1.95, x = 512 - 143 * s, y = 512 - 110 * s
ctx.addArc(center: CGPoint(x: x + 110 * s, y: y + 110 * s), radius: 110 * s, startAngle: -35 * .pi / 180, endAngle: -.pi / 2, clockwise: false)
ctx.addLine(to: CGPoint(x: x + 286 * s, y: y))
ctx.setStrokeColor(.white)
ctx.setLineWidth(27)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.strokePath()
write(ctx.makeImage()!, "Moor/Assets.xcassets/AppIcon.appiconset/icon.png")
