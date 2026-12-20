import DeviceActivity
import ExtensionKit
import ManagedSettings
import SwiftUI

/// Apple only shows usage to this sandboxed extension, so it draws the moon itself.
@main
struct MoorReportExtension: DeviceActivityReportExtension {
    var body: some DeviceActivityReportScene {
        TodayReport { TodayView(usedMinutes: $0) }
    }
}

struct TodayView: View {
    let usedMinutes: Int
    var body: some View {
        TodayHero(usedMinutes: usedMinutes, totalMinutes: Store.load().rules.total)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .preferredColorScheme(.dark)
    }
}

struct TodayReport: DeviceActivityReportScene {
    let context = DeviceActivityReport.Context("today")
    let content: (Int) -> TodayView

    private let limited = Store.load().rules.apps

    /// The filter is not always honoured, so other apps are left out here.
    private func isLimited(_ app: Application) -> Bool {
        limited.contains { ($0.token != nil && $0.token == app.token) || ($0.social != nil && $0.social == app.bundleIdentifier) }
    }

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> Int {
        var seconds: TimeInterval = 0
        for await device in data {
            for await segment in device.activitySegments {
                for await category in segment.categories {
                    for await app in category.applications where isLimited(app.application) {
                        seconds += app.totalActivityDuration
                    }
                }
            }
        }
        return Int(seconds / 60)
    }
}
