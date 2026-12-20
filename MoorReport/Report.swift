import DeviceActivity
import ExtensionKit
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
            .preferredColorScheme(.dark)
    }
}

struct TodayReport: DeviceActivityReportScene {
    let context = DeviceActivityReport.Context("today")
    let content: (Int) -> TodayView

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> Int {
        var seconds: TimeInterval = 0
        for await device in data {
            for await segment in device.activitySegments {
                seconds += segment.totalActivityDuration
            }
        }
        return Int(seconds / 60)
    }
}
