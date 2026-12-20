import FamilyControls
import Observation
import SwiftUI

@MainActor @Observable
final class AppModel {
    enum Tab { case today, rules }

    private(set) var state = Snapshot()
    private(set) var isAuthorized = false
    private(set) var isDemo = false
    /// Social apps on this iPhone. Nil when iOS does not share the list.
    private(set) var installed: [InstalledApp]?
    /// Keeps the splash on screen for a screenshot. Simulator demo only.
    private(set) var holdsSplash = false
    /// Opens Rules at the closed hours for a screenshot. Simulator demo only.
    private(set) var startsAtHours = false
    /// Minutes used today. Nil when iOS does not share them.
    private(set) var usage: Usage?
    var tab = Tab.today
    var isPlanning = false
    var problem: String?

    init() {
        #if DEBUG && targetEnvironment(simulator)
        if let scene = UserDefaults.standard.string(forKey: "demo") {
            isDemo = true
            holdsSplash = scene == "splash"
            isAuthorized = scene != "welcome"
            state = Demo.snapshot(scene)
            usage = scene == "report" ? nil : Demo.usage(of: state.rules.apps)
            installed = scene == "classic" ? nil : Demo.installed
            startsAtHours = scene == "hours"
            if ["rules", "hours", "plan", "apps", "classic"].contains(scene) { tab = .rules }
            isPlanning = scene == "plan"
            return
        }
        #endif
        refresh()
    }

    /// Picks up what the extensions changed and applies whatever matured meanwhile.
    func refresh() {
        guard !isDemo else { return }
        isAuthorized = Installed.isAuthorized
        if isAuthorized { Enforcer.sync() }
        state = Store.load()
    }

    func findApps() async {
        guard !isDemo, isAuthorized else { return }
        installed = await Installed.social()
    }

    func readUsage() async {
        guard !isDemo, isAuthorized, !state.rules.apps.isEmpty else { return }
        usage = await Usage.today(of: state.rules.apps)
    }

    /// Called every second while a countdown is visible.
    func tick(_ now: Date) {
        let due = state.pending.map { now >= $0.appliesAt } ?? false
        let over = state.unlock?.isOver(at: now) ?? false
        guard due || over else { return }
        if isDemo { state.advance(to: now) } else { refresh() }
    }

    func authorize() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await Notifier.requestPermission()
            refresh()
            // Re-granting access after it was switched off must bring everything back.
            if isAuthorized { try Enforcer.arm(state) }
        } catch {
            problem = String(localized: "Moor cannot close anything without Screen Time access. \(error.localizedDescription)")
        }
    }

    func save(_ draft: Rules) {
        let now = Date.now
        if !isDemo { refresh() }
        let pendingBefore = state.pending, planBefore = state.rules.plan
        state.submit(draft, at: now)
        guard !isDemo else { return }

        Store.save(state)
        if state.rules.plan != planBefore { Notifier.follow(state.rules.plan) }
        do {
            try Enforcer.arm(state)
            if state.pending != pendingBefore {
                Enforcer.cancel(.change)
                Notifier.cancelChange()
                if let pending = state.pending {
                    try Enforcer.schedule(pending)
                    Notifier.announce(pending)
                }
            }
        } catch {
            problem = String(localized: "The schedule could not be set. \(error.localizedDescription)")
        }
        Enforcer.shield(state, at: now)
    }

    func requestUnlock() {
        if !isDemo { refresh() }
        state.requestUnlock(at: .now)
        guard !isDemo, let unlock = state.unlock else { return }
        Store.save(state)
        do { try Enforcer.schedule(unlock) } catch {
            problem = String(localized: "The schedule could not be set. \(error.localizedDescription)")
        }
        Notifier.announce(unlock)
    }

    /// Going back to strict is always allowed at once.
    func cancelUnlock() {
        state.unlock = nil
        guard !isDemo else { return }
        Store.save(state)
        Enforcer.cancel(.unlock)
        Notifier.cancelUnlock()
        Enforcer.sync()
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Sample data for simulator screenshots: `-demo open|locked|waiting|rules|plan|hours|apps|classic|report|empty|splash|welcome`.
enum Demo {
    static func usage(of rules: [AppRule]) -> Usage {
        let minutes = ["Instagram": 8.0, "TikTok": 15, "Facebook": 4, "LinkedIn": 5, "Reddit": 2]
        return Usage(
            seconds: Dictionary(uniqueKeysWithValues: minutes.map { ($0.key.lowercased(), $0.value * 60) }),
            limited: Dictionary(uniqueKeysWithValues: rules.map { ($0.id, $0.demoName ?? "") })
        )
    }
    static let installed = SocialApp.all.prefix(6).map { InstalledApp(app: $0) }

    static func snapshot(_ scene: String) -> Snapshot {
        var s = Snapshot()
        let now = Date.now
        s.rules = Rules(total: 90, apps: [
            AppRule(demoName: "Instagram", limit: 30),
            AppRule(demoName: "TikTok", limit: 15),
            AppRule(demoName: "Facebook", limit: 20),
            AppRule(demoName: "LinkedIn"),
            AppRule(demoName: "X", limit: 15),
            AppRule(demoName: "Reddit", limit: 20),
        ])
        s.rules.morning.isOn = scene == "rules" || scene == "hours"
        s.rules.evening.isOn = scene == "rules" || scene == "hours"
        s.reached = Reached(day: Snapshot.dayKey(now), apps: [s.rules.apps[1].id])
        if scene == "locked" || scene == "waiting" { s.reached.total = true }
        if scene == "plan" { s.rules.total = Plan.suggestedStart }
        if scene == "open", let start = Calendar.current.date(byAdding: .day, value: -7, to: Calendar.current.startOfDay(for: now)) {
            s.rules.plan = Plan(from: 150, to: 30, days: 30, start: start)
            s.rules.total = 150
            _ = s.rules.follow(to: now)
        }
        for i in s.rules.apps.indices {
            s.rules.apps[i].social = SocialApp.all.first { $0.name == s.rules.apps[i].demoName }?.id
        }
        if scene == "apps" { s.rules.apps.removeAll { ["X", "Reddit", "LinkedIn"].contains($0.demoName) } }
        if scene == "empty" || scene == "classic" { s = Snapshot() }
        if scene == "waiting" { s.unlock = UnlockRequest(requestedAt: now.addingTimeInterval(-23 * 60)) }
        return s
    }
}
#endif
