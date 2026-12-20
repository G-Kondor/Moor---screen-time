import Foundation
import UserNotifications

enum Notifier {
    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func announce(_ unlock: UnlockRequest) {
        post("unlock.asked", "Kérés rögzítve", "Leghamarabb \(Format.clock(unlock.opensAt))-kor nyílik. Addig minden zárva marad.")
        post("unlock.open", "Nyitva", "\(Format.clock(unlock.closesAt))-ig használhatod az appjaidat.", at: unlock.opensAt)
        post("unlock.closed", "Újra zárva", "Lejárt a 30 perc. Mostantól megint a szabályaid élnek.", at: unlock.closesAt)
    }

    static func announce(_ pending: PendingRules) {
        post("change.live", "Életbe léptek az új szabályok", "Letelt az egy óra.", at: pending.appliesAt)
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
    static func clock(_ date: Date) -> String {
        clock(Snapshot.minute(of: date))
    }

    static func clock(_ minute: DayMinute) -> String {
        String(format: "%d:%02d", (minute / 60) % 24, minute % 60)
    }

    /// "45 p", "1 ó", "1 ó 30 p"
    static func minutes(_ m: Int) -> String {
        switch (m / 60, m % 60) {
        case (0, let min): "\(min) p"
        case (let h, 0): "\(h) ó"
        case (let h, let min): "\(h) ó \(min) p"
        }
    }

    static func countdown(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%02d:%02d", s / 60, s % 60)
    }
}
