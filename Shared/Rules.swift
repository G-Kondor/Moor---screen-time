import Foundation
import ManagedSettings

/// The constants that make Moor strict. They are deliberately not settings.
enum Strictness {
    /// How long every request to loosen a rule has to wait.
    static let wait: TimeInterval = 60 * 60
    /// How long the apps stay open once an unlock request matures.
    /// DeviceActivity refuses intervals shorter than 15 minutes.
    static let openFor: TimeInterval = 30 * 60
}

/// A moment in the day, in minutes after midnight.
typealias DayMinute = Int

struct AppRule: Codable, Equatable, Identifiable {
    var id = UUID()
    /// The opaque token Apple hands out. Nil only for simulator demo rows.
    var token: ApplicationToken?
    var demoName: String?
    /// Bundle identifier of the listed social app this rule was made for.
    var social: String?
    /// Daily minutes for this app alone. Nil means only the total applies.
    var limit: Int?

    func isSameApp(as other: AppRule) -> Bool {
        if let token { return token == other.token }
        return demoName != nil && demoName == other.demoName
    }
}

struct Window: Codable, Equatable {
    var isOn: Bool
    var start: DayMinute
    var end: DayMinute

    static let minimumLength = 15

    /// Length in minutes. A window may run past midnight.
    var length: Int { (end - start + 1440) % 1440 }

    func contains(_ minute: DayMinute) -> Bool {
        guard isOn else { return false }
        return (minute - start + 1440) % 1440 < length
    }

    /// True when every blocked minute of `other` is also blocked here.
    func covers(_ other: Window) -> Bool {
        guard other.isOn else { return true }
        guard isOn else { return false }
        return (other.start - start + 1440) % 1440 + other.length <= length
    }
}

struct Rules: Codable, Equatable {
    var total = Plan.suggestedStart
    var apps: [AppRule] = []
    var morning = Window(isOn: true, start: 6 * 60, end: 9 * 60)
    var evening = Window(isOn: true, start: 21 * 60, end: 6 * 60)

    /// Shrinks `total` day by day. Nil means the total stays as it is.
    var plan: Plan?

    static let totalRange = 5...480
    static let step = 5

    /// An app limit can never be larger than the total.
    func normalized() -> Rules {
        var copy = self
        copy.total = min(max(total, Self.totalRange.lowerBound), Self.totalRange.upperBound)
        if copy.plan?.isValid == false { copy.plan = nil }
        for i in copy.apps.indices {
            if let limit = copy.apps[i].limit {
                copy.apps[i].limit = min(max(limit, Self.step), copy.total)
            }
        }
        return copy
    }

    /// The part of `draft` that may apply right now: whatever is at least as strict as `self`.
    /// Anything looser keeps its current value until the hour is up.
    func strictest(with draft: Rules) -> Rules {
        guard !apps.isEmpty else { return draft.normalized() }
        var result = draft
        result.total = min(total, draft.total)
        if let plan, draft.plan?.isAsStrict(as: plan) != true { result.plan = plan }
        result.morning = draft.morning.covers(morning) ? draft.morning : morning
        result.evening = draft.evening.covers(evening) ? draft.evening : evening
        for current in apps {
            guard let i = result.apps.firstIndex(where: { $0.isSameApp(as: current) }) else {
                result.apps.append(current)
                continue
            }
            result.apps[i].id = current.id
            result.apps[i].limit = [current.limit, result.apps[i].limit].compactMap { $0 }.min()
        }
        return result.normalized()
    }

    /// True when saving `draft` would have to wait an hour, at least in part.
    func loosens(to draft: Rules) -> Bool {
        !strictest(with: draft).hasSameEffect(as: draft.normalized())
    }

    /// Equality that ignores row identity and order.
    func hasSameEffect(as other: Rules) -> Bool {
        total == other.total && plan == other.plan && morning == other.morning && evening == other.evening
            && apps.count == other.apps.count
            && apps.allSatisfy { mine in
                other.apps.contains { $0.isSameApp(as: mine) && $0.limit == mine.limit }
            }
    }
}

struct PendingRules: Codable, Equatable {
    var rules: Rules
    var appliesAt: Date
}

/// "I want it anyway." Opens after an hour, closes by itself.
struct UnlockRequest: Codable, Equatable {
    var requestedAt: Date
    var opensAt: Date { requestedAt.addingTimeInterval(Strictness.wait) }
    var closesAt: Date { opensAt.addingTimeInterval(Strictness.openFor) }

    func isWaiting(at now: Date) -> Bool { now < opensAt }
    func isOpen(at now: Date) -> Bool { now >= opensAt && now < closesAt }
    func isOver(at now: Date) -> Bool { now >= closesAt }
}

/// Limits used up on one calendar day. A new day makes it stale by itself.
struct Reached: Codable, Equatable {
    var day = ""
    var total = false
    var apps: Set<UUID> = []
}
