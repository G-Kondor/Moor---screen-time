import SwiftUI

/// Moor's mark: a large and a small circle that are really one line.
/// Follow it inwards and you come out on the outside. The small one is the large one divided by phi squared.
struct LogoShape: Shape {
    static let phi = (1 + 5.0.squareRoot()) / 2

    /// How far the line stops before passing under itself, relative to the outer radius.
    private static let gap = 0.33

    /// One unit-sized stroke of two turns that starts and ends at the crossing.
    private static let points: [CGPoint] = {
        let inner = 1 / (phi * phi)
        let middle = (1 + inner) / 2, swing = (1 - inner) / 2
        let clearance = gap / (2 * .pi * middle)
        return (0...720).map { step in
            let turn = clearance + (2 - 2 * clearance) * Double(step) / 720
            let radius = middle - swing * sin(.pi * turn)
            let angle = turn * 2 * .pi - .pi / 4
            return CGPoint(x: radius * cos(angle), y: -radius * sin(angle))
        }
    }()

    private static let bounds: CGRect = {
        let xs = points.map(\.x), ys = points.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }()

    func path(in rect: CGRect) -> Path {
        let box = Self.bounds
        let scale = min(rect.width / box.width, rect.height / box.height)
        var path = Path()
        path.addLines(Self.points.map {
            CGPoint(x: rect.midX + ($0.x - box.midX) * scale, y: rect.midY + ($0.y - box.midY) * scale)
        })
        return path
    }
}
