import Foundation

/// A way down in small steps: the daily total shrinks a little every day until it reaches the goal.
struct Plan: Codable, Equatable {
    /// Minutes on the first day.
    var from: Int
    /// Minutes on the last day, and from then on.
    var to: Int
    var days: Int
    /// The start of the first day.
    var start: Date

    static let lengths = [14, 30, 60]
    /// Close to what people spend on social media on average, so the first day is doable.
    static let suggestedStart = 150

    static func suggestedGoal(from start: Int) -> Int {
        start >= 60 ? 30 : max(Rules.step, start / 2 / Rules.step * Rules.step)
    }

    var isValid: Bool { to >= Rules.step && to < from && days > 1 }

    /// 1 on the first day. Runs past `days` once the plan is over.
    func day(on date: Date, calendar: Calendar = .current) -> Int {
        let passed = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0
        return max(0, passed) + 1
    }

    func total(onDay day: Int) -> Int {
        let step = min(max(day, 1), days) - 1
        return from - Int((Double((from - to) * step) / Double(days - 1)).rounded())
    }

    func total(on date: Date, calendar: Calendar = .current) -> Int {
        total(onDay: day(on: date, calendar: calendar))
    }

    func date(ofDay day: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: day - 1, to: calendar.startOfDay(for: start)) ?? start
    }

    /// True when no coming day allows more than `other` would.
    func isAsStrict(as other: Plan) -> Bool {
        let first = max(start, other.start)
        return (0...max(days, other.days)).allSatisfy { offset in
            let date = Calendar.current.date(byAdding: .day, value: offset, to: first) ?? first
            return total(on: date) <= other.total(on: date)
        }
    }
}

extension Rules {
    /// Brings the total down to where the plan is today. A finished plan leaves its goal behind as the total.
    /// Returns true if anything changed.
    mutating func follow(to now: Date) -> Bool {
        guard let plan else { return false }
        let before = self
        total = min(total, plan.total(on: now))
        if plan.day(on: now) > plan.days { self.plan = nil }
        self = normalized()
        return self != before
    }
}

/// What Moor says along the way. One small thing a day.
enum Coach {
    static func line(for plan: Plan, on day: Int, slipped: Bool) -> String {
        if slipped { return String(localized: "Slips happen. The plan carries on tomorrow.") }
        if day >= plan.days { return String(localized: "You made it. This is your new normal.") }
        return tips[(day - 1) % tips.count]
    }

    static var tips: [String] {
        [
            String(localized: "Just notice when you reach for your phone. That is enough for today."),
            String(localized: "Move social apps off your first Home Screen."),
            String(localized: "Let your phone sleep outside the bedroom tonight."),
            String(localized: "Pick one thing you would rather do with the time you win back."),
            String(localized: "Leave your phone in another room while you eat."),
            String(localized: "Turn off notifications from social apps."),
            String(localized: "The next time you want to scroll, take a short walk first."),
        ]
    }
}
