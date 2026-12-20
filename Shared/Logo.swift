import SwiftUI

/// Moor's mark: one line that goes round the loop once, then leaves it.
struct LogoShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Drawn on a 286 x 220 grid: a ring of radius 110 whose line runs on to the right.
        let scale = min(rect.width / 286, rect.height / 220)
        let origin = CGPoint(x: rect.midX - 143 * scale, y: rect.midY - 110 * scale)
        let centre = CGPoint(x: origin.x + 110 * scale, y: origin.y + 110 * scale)
        var path = Path()
        path.addArc(center: centre, radius: 110 * scale, startAngle: .degrees(35), endAngle: .degrees(90), clockwise: true)
        path.addLine(to: CGPoint(x: origin.x + 286 * scale, y: origin.y + 220 * scale))
        return path
    }
}
