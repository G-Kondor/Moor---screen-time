import SwiftUI

/// Moor's mark: a large and a small circle that are really one line, coming to rest on a flat base.
/// Follow it from the inside and you end up outside. The small circle is the large one divided by phi squared.
/// Stroke it with butt caps: both ends are meant to be cut square.
struct LogoShape: Shape {
    static let phi = (1 + 5.0.squareRoot()) / 2

    private static func point(_ turn: Double) -> CGPoint {
        let inner = 1 / (phi * phi)
        let radius = (1 + inner) / 2 - (1 - inner) / 2 * sin(.pi * turn)
        let angle = turn * 2 * .pi - .pi / 4
        return CGPoint(x: radius * cos(angle), y: -radius * sin(angle))
    }

    private static func slope(_ turn: Double) -> CGVector {
        let a = point(turn - 1e-5), b = point(turn + 1e-5)
        return CGVector(dx: (b.x - a.x) / 2e-5, dy: (b.y - a.y) / 2e-5)
    }

    /// Where `value` crosses zero between two turns.
    private static func root(_ low: Double, _ high: Double, _ value: (Double) -> Double) -> Double {
        var low = low, high = high
        let sign = value(low) > 0
        for _ in 0..<40 {
            let middle = (low + high) / 2
            if (value(middle) > 0) == sign { low = middle } else { high = middle }
        }
        return low
    }

    /// One unit-sized stroke, from the rightmost point of the small circle to the end of the base.
    private static let line: Path = {
        let start = root(0.02, 0.3) { slope($0).dx }
        let bottom = root(1.7, 1.95) { slope($0).dy }
        let right = point(root(1, 1.3) { slope($0).dx })
        let count = 32, step = (bottom - start) / Double(count)
        var path = Path()
        path.move(to: point(start))
        for i in 0..<count {
            let a = start + Double(i) * step, b = a + step
            let (p, q, u, v) = (point(a), point(b), slope(a), slope(b))
            path.addCurve(
                to: q,
                control1: CGPoint(x: p.x + u.dx * step / 3, y: p.y + u.dy * step / 3),
                control2: CGPoint(x: q.x - v.dx * step / 3, y: q.y - v.dy * step / 3)
            )
        }
        // Half a line width further than the circle's centre line, so both end flush.
        path.addLine(to: CGPoint(x: right.x + 0.045, y: point(bottom).y))
        return path
    }()

    func path(in rect: CGRect) -> Path {
        let box = Self.line.boundingRect
        let scale = min(rect.width / box.width, rect.height / box.height)
        return Self.line.applying(
            CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: scale, y: scale)
                .translatedBy(x: -box.midX, y: -box.midY)
        )
    }
}
