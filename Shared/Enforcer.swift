import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

extension DeviceActivityName {
    static let day = Self("day")
    static let morning = Self("morning")
    static let evening = Self("evening")
    static let unlock = Self("unlock")
    static let change = Self("change")
}

extension DeviceActivityEvent.Name {
    static let total = Self("total")
    static func app(_ id: UUID) -> Self { Self("app.\(id.uuidString)") }
    var appID: UUID? { rawValue.hasPrefix("app.") ? UUID(uuidString: String(rawValue.dropFirst(4))) : nil }
}

/// Turns a snapshot into real shields and schedules. Called from the app and from the extensions.
enum Enforcer {
    private static let settings = ManagedSettingsStore()

    /// Recomputes the shields from the saved state. Safe to call at any time.
    /// `slack` absorbs system callbacks that arrive a moment before their boundary.
    static func sync(now: Date = .now, slack: TimeInterval = 0) {
        let moment = now.addingTimeInterval(slack)
        var state = Store.load()
        let before = state
        let rulesChanged = state.advance(to: moment)
        if state != before { Store.save(state) }
        if rulesChanged { try? arm(state) }
        if state.rules.plan != before.rules.plan { Notifier.follow(state.rules.plan) }
        shield(state, at: moment)
    }

    static func shield(_ state: Snapshot, at now: Date) {
        let tokens = Set(state.blockedApps(at: now).compactMap(\.token)).subtracting(Store.neverBlocked)
        settings.shield.applications = tokens.isEmpty ? nil : tokens
        // Without this, moving the clock forward would skip the hour.
        settings.dateAndTime.requireAutomaticDateAndTime = state.rules.apps.isEmpty ? nil : true
    }

    /// (Re)starts the daily counters and the two windows.
    static func arm(_ state: Snapshot) throws {
        let center = DeviceActivityCenter()
        let rules = state.rules
        let tokens = Set(rules.apps.compactMap(\.token))
        guard !tokens.isEmpty else {
            center.stopMonitoring([.day, .morning, .evening])
            return
        }

        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [
            .total: event(tokens, minutes: rules.total)
        ]
        for app in rules.apps {
            if let token = app.token, let limit = app.limit {
                events[.app(app.id)] = event([token], minutes: limit)
            }
        }
        try center.startMonitoring(
            .day,
            during: DeviceActivitySchedule(
                intervalStart: DateComponents(hour: 0, minute: 0, second: 0),
                intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
                repeats: true
            ),
            events: events
        )
        try arm(.morning, rules.morning, center)
        try arm(.evening, rules.evening, center)
    }

    /// Past activity counts, so restarting the monitor never hands back used minutes.
    private static func event(_ tokens: Set<ApplicationToken>, minutes: Int) -> DeviceActivityEvent {
        DeviceActivityEvent(
            applications: tokens,
            threshold: DateComponents(hour: minutes / 60, minute: minutes % 60),
            includesPastActivity: true
        )
    }

    private static func arm(_ name: DeviceActivityName, _ window: Window, _ center: DeviceActivityCenter) throws {
        guard window.isOn else {
            center.stopMonitoring([name])
            return
        }
        try center.startMonitoring(name, during: schedule(for: window))
    }

    static func schedule(for window: Window) -> DeviceActivitySchedule {
        DeviceActivitySchedule(
            intervalStart: DateComponents(hour: window.start / 60, minute: window.start % 60),
            intervalEnd: DateComponents(hour: window.end / 60, minute: window.end % 60),
            repeats: true
        )
    }

    /// Wakes the monitor extension at the moments an unlock opens and closes.
    static func schedule(_ unlock: UnlockRequest) throws {
        try once(.unlock, from: unlock.opensAt, to: unlock.closesAt)
    }

    static func schedule(_ pending: PendingRules) throws {
        try once(.change, from: pending.appliesAt, to: pending.appliesAt.addingTimeInterval(Strictness.openFor))
    }

    static func cancel(_ name: DeviceActivityName) {
        DeviceActivityCenter().stopMonitoring([name])
    }

    private static func once(_ name: DeviceActivityName, from: Date, to: Date) throws {
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        try DeviceActivityCenter().startMonitoring(name, during: DeviceActivitySchedule(
            intervalStart: Calendar.current.dateComponents(parts, from: from),
            intervalEnd: Calendar.current.dateComponents(parts, from: to),
            repeats: false
        ))
    }

    /// Records a used-up limit reported by the system.
    static func reach(_ name: DeviceActivityEvent.Name, now: Date = .now) {
        var state = Store.load()
        let day = Snapshot.dayKey(now)

        // iOS 26 is known to fire thresholds early. Nobody can use 60 minutes by 00:10,
        // so an impossible event is dropped and the counter restarted (a few times at most).
        let limit = name == .total ? state.rules.total : state.rules.apps.first { $0.id == name.appID }?.limit
        guard let limit else { return }
        if Snapshot.minute(of: now) < limit - 1 {
            if Store.countRearm(on: day) <= 5 { try? arm(state) }
            return
        }

        if state.reached.day != day { state.reached = Reached(day: day) }
        if name == .total { state.reached.total = true } else if let id = name.appID { state.reached.apps.insert(id) }
        Store.save(state)
        shield(state, at: now)
    }
}
