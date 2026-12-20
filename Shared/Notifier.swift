import Foundation
import UserNotifications

enum Notifier {
    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func announce(_ unlock: UnlockRequest) {
        post("unlock.asked", String(localized: "Request received"), String(localized: "Opens at \(Format.clock(unlock.opensAt)) at the earliest. Everything stays closed until then."))
        post("unlock.open", String(localized: "Open"), String(localized: "You can use your apps until \(Format.clock(unlock.closesAt))."), at: unlock.opensAt)
        post("unlock.closed", String(localized: "Closed again"), String(localized: "The 30 minutes are up. Your rules apply again."), at: unlock.closesAt)
    }

    static func announce(_ pending: PendingRules) {
        post("change.live", String(localized: "Your new rules are live"), String(localized: "The hour is up."), at: pending.appliesAt)
    }

    /// One message a week and one at the goal. Replaces those of any earlier plan.
    static func follow(_ plan: Plan?) {
        remove((1...9).map { "plan.week.\($0)" } + ["plan.goal"])
        guard let plan else { return }
        for week in 1...9 where week * 7 + 1 < plan.days {
            let day = week * 7 + 1
            post("plan.week.\(week)", String(localized: "Week \(String(week)) done"),
                 String(localized: "Today’s limit is \(Format.minutes(plan.total(onDay: day))). You started at \(Format.minutes(plan.from))."),
                 at: morning(of: day, in: plan))
        }
        post("plan.goal", String(localized: "You reached your goal"),
             String(localized: "\(Format.minutes(plan.to)) a day is your limit from now on."), at: morning(of: plan.days, in: plan))
    }

    private static func morning(of day: Int, in plan: Plan) -> Date {
        let date = plan.date(ofDay: day)
        return Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
    }

    static func cancelUnlock() { remove(["unlock.asked", "unlock.open", "unlock.closed"]) }
    static func cancelChange() { remove(["change.live"]) }

    private static func remove(_ ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    private static func post(_ id: String, _ title: String, _ body: String, at date: Date? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = date.map {
            UNTimeIntervalNotificationTrigger(timeInterval: max(1, $0.timeIntervalSinceNow), repeats: false)
        }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

enum Format {
    /// 12 or 24 hours, as the phone is set.
    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func clock(_ minute: DayMinute) -> String {
        clock(Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(minute) * 60))
    }

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).day())
    }

    /// "45m", "1h", "1h 30m"
    static func minutes(_ m: Int) -> String {
        switch (m / 60, m % 60) {
        case (0, let min): String(localized: "\(String(min))m")
        case (let h, 0): String(localized: "\(String(h))h")
        case (let h, let min): String(localized: "\(String(h))h \(String(min))m")
        }
    }

    static func countdown(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%02d:%02d", s / 60, s % 60)
    }
}
