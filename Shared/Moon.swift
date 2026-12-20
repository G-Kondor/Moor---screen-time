import SwiftUI

/// The lit part of a moon. `lit` 1 is full, 0 is new.
struct MoonPhase: Shape {
    var lit: Double
    var animatableData: Double {
        get { lit }
        set { lit = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let lit = min(max(lit, 0), 1)
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        // The terminator is half an ellipse whose width runs from +r to -r.
        let w = r * (1 - 2 * lit)
        let k = 0.5522847498
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        p.addCurve(
            to: CGPoint(x: c.x + w, y: c.y),
            control1: CGPoint(x: c.x + w * k, y: c.y + r),
            control2: CGPoint(x: c.x + w, y: c.y + r * k)
        )
        p.addCurve(
            to: CGPoint(x: c.x, y: c.y - r),
            control1: CGPoint(x: c.x + w, y: c.y - r * k),
            control2: CGPoint(x: c.x + w * k, y: c.y - r)
        )
        p.closeSubpath()
        return p
    }
}

/// Moor's one image: the day's allowance as a waning moon.
struct Moon: View {
    var lit: Double

    var body: some View {
        ZStack {
            MoonPhase(lit: lit)
                .fill(.white)
                .blur(radius: 46)
                .opacity(0.38)
            Circle()
                .fill(Color(white: 0.055))
            MoonPhase(lit: lit)
                .fill(LinearGradient(colors: [.white, Color(white: 0.80)], startPoint: .topTrailing, endPoint: .bottomLeading))
            Circle()
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// The hero of the Today screen. Also drawn by the report extension, which alone knows real usage.
struct TodayHero: View {
    var usedMinutes: Int
    var totalMinutes: Int

    private var left: Int { max(0, totalMinutes - usedMinutes) }

    var body: some View {
        VStack(spacing: 30) {
            Moon(lit: totalMinutes > 0 ? Double(left) / Double(totalMinutes) : 0)
                .frame(width: 208, height: 208)
            VStack(spacing: 4) {
                Text(Format.minutes(left))
                    .font(.system(size: 58, weight: .semibold))
                    .tracking(-1.6)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("maradt a napi \(Format.minutes(totalMinutes)) keretből")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
