import SwiftUI

/// Moor's mark: three rings, each smaller than the last by the golden ratio, that are really one line.
/// Follow it inwards and you come out on the outside.
struct LogoShape: Shape {
    static let phi = (1 + 5.0.squareRoot()) / 2

    private static let rings = 3
    /// The part of a turn in which the line moves from one ring to the next.
    private static let shift = 0.5
    /// How far the line stops before passing under itself, relative to the outer radius.
    private static let gap = 0.165
    private static let tilt = -135.0 * .pi / 180

    /// Distance from the centre after `turn` turns. The outermost ring is 1.
    private static func radius(_ turn: Double) -> Double {
        let turn = turn.truncatingRemainder(dividingBy: Double(rings))
        let ring = Int(turn)
        let x = min((turn - Double(ring)) / shift, 1)
        let eased = x * x * x * (x * (6 * x - 15) + 10)
        let from = pow(phi, -Double(ring)), to = pow(phi, -Double((ring + 1) % rings))
        return from + (to - from) * eased
    }

    /// The turns at which a ring passes under the stretch that leads from the innermost ring back out.
    private static let crossings: [Double] = (0..<rings - 1).map { ring in
        var low = 0.0, high = shift
        for _ in 0..<50 {
            let middle = (low + high) / 2
            if radius(Double(rings - 1) + middle) < radius(Double(ring) + middle) { low = middle } else { high = middle }
        }
        return Double(ring) + low
    }

    /// Unit-sized strokes, computed once.
    private static let strokes: [[CGPoint]] = crossings.indices.map { i in
        func clearance(_ turn: Double) -> Double { gap / (2 * .pi * radius(turn)) }
        let isLast = i == crossings.count - 1
        let next = isLast ? crossings[0] : crossings[i + 1]
        let start = crossings[i] + clearance(crossings[i])
        let end = next - clearance(next) + (isLast ? Double(rings) : 0)
        return (0...360).map { step in
            let turn = start + (end - start) * Double(step) / 360
            let angle = turn * 2 * .pi + tilt
            return CGPoint(x: radius(turn) * cos(angle), y: -radius(turn) * sin(angle))
        }
    }

    private static let bounds: CGRect = {
        let all = strokes.joined()
        let xs = all.map(\.x), ys = all.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }()

    func path(in rect: CGRect) -> Path {
        let box = Self.bounds
        let scale = min(rect.width / box.width, rect.height / box.height)
        var path = Path()
        for stroke in Self.strokes {
            path.addLines(stroke.map {
                CGPoint(x: rect.midX + ($0.x - box.midX) * scale, y: rect.midY + ($0.y - box.midY) * scale)
            })
        }
        return path
    }
}
