import DeviceActivity
import ManagedSettings
import SwiftUI

/// Minutes spent in the limited apps today.
struct Usage: Equatable {
    var total = 0
    var apps: [UUID: Int] = [:]

    /// iOS reports every app on the phone, whatever the filter says, so only the limited ones are counted.
    init(seconds: [String: TimeInterval], limited: [UUID: String]) {
        let used = limited.mapValues { seconds[$0.lowercased()] ?? 0 }
        total = Int(used.values.reduce(0, +) / 60)
        apps = used.mapValues { Int($0 / 60) }
    }

    /// Nil when iOS does not let Moor read usage. The report extension then draws it instead.
    @MainActor
    static func today(of rules: [AppRule]) async -> Usage? {
        guard #available(iOS 26.4, *), Installed.sharesData, let limited = await Installed.identifiers(of: rules) else { return nil }
        let start = Calendar.current.startOfDay(for: .now)
        let filter = DeviceActivityFilter(
            segment: .daily(during: DateInterval(start: start, duration: 86_400)),
            applications: Set(rules.compactMap(\.token))
        )
        var seconds = try? await read(filter, .live)
        if seconds == nil { seconds = try? await read(filter, .cached) }
        return seconds.map { Usage(seconds: $0, limited: limited) }
    }

    @available(iOS 26.4, *)
    private static func read(_ filter: DeviceActivityFilter, _ policy: DeviceActivityData.Policy) async throws -> [String: TimeInterval] {
        var seconds: [String: TimeInterval] = [:]
        for try await device in DeviceActivityData.activityData(filteredBy: filter, using: policy) {
            for await segment in device.activitySegments {
                for await category in segment.categories {
                    for await app in category.applications {
                        if let id = app.application.bundleIdentifier { seconds[id.lowercased(), default: 0] += app.totalActivityDuration }
                    }
                }
            }
        }
        return seconds
    }
}

/// What is happening right now, in words. Never depends on usage data, so it is always there.
struct Status: Equatable {
    var title: String
    var detail: String?

    init(_ state: Snapshot, at now: Date) {
        let closed = state.blockedApps(at: now).count
        if let unlock = state.unlock, unlock.isWaiting(at: now) {
            title = String(localized: "Unlock requested")
            detail = String(localized: "Your apps open at \(Format.clock(unlock.opensAt)) for 30 minutes.")
        } else if let unlock = state.unlock, unlock.isOpen(at: now) {
            title = String(localized: "Open for now")
            detail = String(localized: "Your apps close again at \(Format.clock(unlock.closesAt)).")
        } else if let reason = state.globalReason(at: now) {
            title = String(localized: "Your apps are closed")
            detail = switch reason {
            case .morning: String(localized: "These are your morning closed hours.")
            case .evening: String(localized: "These are your evening closed hours.")
            case .total, .app: String(localized: "Today’s \(Format.minutes(state.rules.total)) is used up.")
            }
        } else {
            title = closed == 0
                ? String(localized: "Your apps are open")
                : String(localized: "\(String(closed)) of \(String(state.rules.apps.count)) apps closed")
            detail = closed > 0
                ? String(localized: "The locked ones used up their own limit.")
                : state.nextClosing(after: now).map { String(localized: "Closed hours start at \(Format.clock($0)).") }
        }
    }
}
