import Foundation

/// Why an app is closed, in order of precedence.
enum BlockReason: Equatable {
    case morning, evening, total, app
}

/// Everything that decides what is blocked. Pure, so it can be tested without a phone.
struct Snapshot: Equatable {
    var rules = Rules()
    var pending: PendingRules?
    var unlock: UnlockRequest?
    var reached = Reached()

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    static func minute(of date: Date, calendar: Calendar = .current) -> DayMinute {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// The reason everything is closed, or nil when only single apps (or none) are.
    func globalReason(at now: Date, calendar: Calendar = .current) -> BlockReason? {
        if unlock?.isOpen(at: now) == true { return nil }
        let minute = Self.minute(of: now, calendar: calendar)
        if rules.morning.contains(minute) { return .morning }
        if rules.evening.contains(minute) { return .evening }
        if reached.day == Self.dayKey(now, calendar: calendar), reached.total { return .total }
        return nil
    }

    func reason(for app: AppRule, at now: Date, calendar: Calendar = .current) -> BlockReason? {
        if unlock?.isOpen(at: now) == true { return nil }
        if let global = globalReason(at: now, calendar: calendar) { return global }
        if reached.day == Self.dayKey(now, calendar: calendar), reached.apps.contains(app.id) { return .app }
        return nil
    }

    func blockedApps(at now: Date, calendar: Calendar = .current) -> [AppRule] {
        rules.apps.filter { reason(for: $0, at: now, calendar: calendar) != nil }
    }

    /// Saves an edit. Stricter parts apply now, looser parts in an hour.
    mutating func submit(_ draft: Rules, at now: Date) {
        let draft = draft.normalized()
        // Saving the same waiting change again must not restart or shorten its hour.
        if let pending, pending.rules.hasSameEffect(as: draft) { return }
        let immediate = rules.strictest(with: draft)
        replaceRules(with: immediate)
        pending = immediate.hasSameEffect(as: draft)
            ? nil
            : PendingRules(rules: draft, appliesAt: now.addingTimeInterval(Strictness.wait))
    }

    /// Applies whatever has matured and drops whatever is over. Returns true if the rules changed.
    @discardableResult
    mutating func advance(to now: Date) -> Bool {
        if unlock?.isOver(at: now) == true { unlock = nil }
        var changed = false
        if let due = pending, now >= due.appliesAt {
            pending = nil
            replaceRules(with: due.rules.normalized())
            changed = true
        }
        // What waits has to keep up with the plan too.
        _ = pending?.rules.follow(to: now)
        return rules.follow(to: now) || changed
    }

    /// A second request never moves the clock of the first one.
    mutating func requestUnlock(at now: Date) {
        if let unlock, !unlock.isOver(at: now) { return }
        unlock = UnlockRequest(requestedAt: now)
    }

    /// Only limits that actually grew are re-opened, so an edit cannot reset the day.
    private mutating func replaceRules(with new: Rules) {
        if new.total > rules.total { reached.total = false }
        var next = new
        for i in next.apps.indices {
            guard let old = rules.apps.first(where: { $0.isSameApp(as: next.apps[i]) }) else { continue }
            next.apps[i].id = old.id
            let grew = (next.apps[i].limit ?? .max) > (old.limit ?? .max)
            if grew { reached.apps.remove(old.id) }
        }
        rules = next
    }
}
