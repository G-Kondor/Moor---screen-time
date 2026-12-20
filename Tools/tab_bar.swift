// Prints a fingerprint of the tab bar area, or nothing while the splash still covers it.
import AppKit
let image = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))!
var sum = 0.0, brightest = 0.0
for y in stride(from: image.pixelsHigh - 260, to: image.pixelsHigh - 60, by: 4) {
    for x in stride(from: 200, to: image.pixelsWide - 200, by: 4) {
        let light = image.colorAt(x: x, y: y)!.brightnessComponent
        sum += light
        brightest = max(brightest, light)
    }
}
if brightest > 0.9 { print(Int(sum * 10)) }
