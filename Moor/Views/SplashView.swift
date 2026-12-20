import SwiftUI

/// Continues the static launch screen, which shows the same gradient, and draws the logo on it.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = 0.0
    let onFinish: () -> Void

    var body: some View {
        LogoShape()
            .trim(from: 0, to: reduceMotion ? 1 : drawn)
            .stroke(.white, style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
            .frame(width: 76, height: 76)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                Image("SplashGradient").resizable().scaledToFill()
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .task {
                withAnimation(.easeInOut(duration: 1.0)) { drawn = 1 }
                try? await Task.sleep(for: .seconds(1.35))
                onFinish()
            }
    }
}
