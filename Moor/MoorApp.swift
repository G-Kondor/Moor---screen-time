import SwiftUI

@main
struct MoorApp: App {
    @State private var model = AppModel()
    @State private var isLaunching = true
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .overlay {
                    if isLaunching {
                        SplashView {
                            guard !model.holdsSplash else { return }
                            withAnimation(.easeOut(duration: 0.35)) { isLaunching = false }
                        }
                        .transition(.opacity)
                    }
                }
                .preferredColorScheme(.dark)
                .tint(.white)
                .onChange(of: phase, initial: true) {
                    if phase == .active { model.refresh() }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        if model.isAuthorized {
            TabView(selection: $model.tab) {
                Tab("Today", systemImage: "moon.fill", value: AppModel.Tab.today) { TodayView() }
                Tab("Rules", systemImage: "slider.horizontal.3", value: AppModel.Tab.rules) { RulesView() }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            WelcomeView()
        }
    }
}
