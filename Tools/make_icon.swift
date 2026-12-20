// swift Tools/make_icon.swift Moor/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit

let size = 1024.0
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(.black)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let c = CGPoint(x: 512, y: 512), r = 300.0, w = r * (1 - 2 * 0.34), k = 0.5522847498
func moon(_ r: Double) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: c.x, y: c.y - r))
    p.addArc(center: c, radius: r, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
    p.addCurve(to: CGPoint(x: c.x + w, y: c.y), control1: CGPoint(x: c.x + w * k, y: c.y + r), control2: CGPoint(x: c.x + w, y: c.y + r * k))
    p.addCurve(to: CGPoint(x: c.x, y: c.y - r), control1: CGPoint(x: c.x + w, y: c.y - r * k), control2: CGPoint(x: c.x + w * k, y: c.y - r))
    p.closeSubpath()
    return p
}
ctx.setFillColor(CGColor(gray: 0.10, alpha: 1))
ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
ctx.setShadow(offset: .zero, blur: 90, color: CGColor(gray: 1, alpha: 0.5))
ctx.setFillColor(.white)
ctx.addPath(moon(r))
ctx.fillPath()
let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
