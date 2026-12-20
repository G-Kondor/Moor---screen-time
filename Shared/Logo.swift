import SwiftUI

/// Moor's mark: a large and a small circle that are really one line, coming to rest on a flat base.
/// Follow it from the inside and you end up outside. The small circle is the large one divided by phi squared.
/// The inner end is round. The base runs on past its end and `LogoCut` takes it off at 45 degrees.
struct LogoShape: Shape {
    static let phi = (1 + 5.0.squareRoot()) / 2
    /// Line width as a part of the logo's size.
    static let weight = 0.05

    static func stroke(for size: Double) -> StrokeStyle {
        StrokeStyle(lineWidth: size * weight, lineCap: .round, lineJoin: .round)
    }

    /// The finished mark as one outline to fill.
    static func outline(in rect: CGRect) -> Path {
        LogoShape().path(in: rect)
            .strokedPath(stroke(for: min(rect.width, rect.height)))
            .intersection(LogoCut().path(in: rect))
    }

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
    private static let drawing: (line: Path, box: CGRect) = {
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
        // Far enough for the round cap to fall outside the cut.
        path.addLine(to: CGPoint(x: right.x + 0.3, y: point(bottom).y))
        let box = CGRect(x: path.boundingRect.minX, y: path.boundingRect.minY,
                     width: right.x + 0.045 - path.boundingRect.minX, height: path.boundingRect.height)
        return (path, box)
    }()

    /// Where the base ends, right below the edge of the large circle.
    static func end(in rect: CGRect) -> CGPoint {
        let box = drawing.box
        let scale = min(rect.width / box.width, rect.height / box.height)
        return CGPoint(x: rect.midX + box.width / 2 * scale, y: rect.midY + box.height / 2 * scale)
    }

    func path(in rect: CGRect) -> Path {
        let (line, box) = Self.drawing
        let scale = min(rect.width / box.width, rect.height / box.height)
        return line.applying(
            CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: scale, y: scale)
                .translatedBy(x: -box.midX, y: -box.midY)
        )
    }
}

/// What stays of the mark: everything except what lies beyond the slanted end of the base.
struct LogoCut: Shape {
    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        let half = size * LogoShape.weight / 2
        let end = LogoShape.end(in: rect)
        let tip = CGPoint(x: end.x, y: end.y + half)
        let far = size * 2
        var path = Path()
        path.addLines([
            CGPoint(x: tip.x - far, y: tip.y - far),
            CGPoint(x: tip.x + far, y: tip.y - far),
            CGPoint(x: tip.x + far, y: tip.y - half * 3),
            CGPoint(x: tip.x - half * 3, y: tip.y - half * 3),
            CGPoint(x: tip.x + half, y: tip.y + half),
            CGPoint(x: tip.x - far, y: tip.y + half),
        ])
        path.closeSubpath()
        return path
    }
}
