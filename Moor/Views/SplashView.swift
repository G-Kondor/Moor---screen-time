import SwiftUI

/// Continues the static launch screen, which shows the same gradient, and draws the logo on it.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = 0.0
    let onFinish: () -> Void

    var body: some View {
        LogoShape()
            .trim(from: 0, to: reduceMotion ? 1 : drawn)
            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            .frame(width: 124, height: 96)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                Image("SplashGradient").resizable().scaledToFill()
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .task {
                withAnimation(.easeInOut(duration: 0.8)) { drawn = 1 }
                try? await Task.sleep(for: .seconds(1.15))
                onFinish()
            }
    }
}
