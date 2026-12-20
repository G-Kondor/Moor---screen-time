// Puts a caption above a simulator screenshot: swift Tools/frame_screen.swift shot.png "Caption" out.png
import AppKit
let a = CommandLine.arguments
let size = NSSize(width: 1206, height: 2622)
// App Store Connect refuses images with an alpha channel.
let ctx = CGContext(data: nil, width: 1206, height: 2622, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
NSImage(contentsOfFile: "Moor/Assets.xcassets/SplashGradient.imageset/gradient.png")!.draw(in: NSRect(origin: .zero, size: size))
let style = NSMutableParagraphStyle()
style.alignment = .center
style.maximumLineHeight = 104
let text = NSAttributedString(string: a[2], attributes: [
    .font: NSFont.systemFont(ofSize: 90, weight: .semibold), .kern: -2.2, .foregroundColor: NSColor.white, .paragraphStyle: style])
let box = text.boundingRect(with: NSSize(width: 1060, height: 900), options: .usesLineFragmentOrigin)
precondition(box.height <= 210, "caption needs more than two lines")
text.draw(with: NSRect(x: 73, y: 2322 - box.height / 2, width: 1060, height: box.height), options: .usesLineFragmentOrigin)
let height = 2060.0, width = height * 1206 / 2622
let frame = NSRect(x: (1206 - width) / 2, y: 80, width: width, height: height)
let path = NSBezierPath(roundedRect: frame, xRadius: 120, yRadius: 120)
NSGraphicsContext.saveGraphicsState()
path.addClip()
NSImage(contentsOfFile: a[1])!.draw(in: frame)
NSGraphicsContext.restoreGraphicsState()
NSColor(white: 1, alpha: 0.22).setStroke()
path.lineWidth = 4
path.stroke()
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
