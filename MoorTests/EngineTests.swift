import DeviceActivity
import XCTest
@testable import Moor

final class EngineTests: XCTestCase {
    private let noon = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
    private func at(_ h: Int, _ m: Int = 0) -> Date { Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: noon)! }

    private func state() -> Snapshot {
        var s = Snapshot()
        s.rules = Rules(total: 60, apps: [AppRule(demoName: "A", limit: 20), AppRule(demoName: "B")])
        return s
    }

    func testAppLimitNeverExceedsTotal() {
        var r = state().rules
        r.apps[0].limit = 500
        XCTAssertEqual(r.normalized().apps[0].limit, 60)
        r.total = 10
        XCTAssertEqual(r.normalized().apps[0].limit, 10)
    }

    func testWindowsBlockEverything() {
        let s = state()
        XCTAssertEqual(s.globalReason(at: at(6)), .morning)
        XCTAssertEqual(s.globalReason(at: at(8, 59)), .morning)
        XCTAssertNil(s.globalReason(at: at(9)))
        XCTAssertEqual(s.globalReason(at: at(21)), .evening)
        XCTAssertEqual(s.globalReason(at: at(2)), .evening)
        XCTAssertEqual(s.blockedApps(at: at(2)).count, 2)
    }

    func testLimitsLastUntilMidnight() {
        var s = state()
        s.reached = Reached(day: Snapshot.dayKey(noon), apps: [s.rules.apps[0].id])
        XCTAssertEqual(s.blockedApps(at: noon).map(\.demoName), ["A"])
        s.reached.total = true
        XCTAssertEqual(s.blockedApps(at: noon).count, 2)
        XCTAssertTrue(s.blockedApps(at: noon.addingTimeInterval(86_400)).isEmpty)
    }

    func testUnlockTakesExactlyOneHourAndClosesAgain() {
        XCTAssertEqual(Strictness.wait, 3600)
        var s = state()
        s.reached = Reached(day: Snapshot.dayKey(noon), total: true)
        s.requestUnlock(at: noon)
        s.requestUnlock(at: noon.addingTimeInterval(600)) // asking again changes nothing
        XCTAssertEqual(s.blockedApps(at: noon.addingTimeInterval(3599)).count, 2)
        XCTAssertEqual(s.blockedApps(at: noon.addingTimeInterval(3600)).count, 0)
        XCTAssertEqual(s.blockedApps(at: noon.addingTimeInterval(3600 + 1800)).count, 2)
    }

    func testStricterAppliesNowLooserWaits() {
        var s = state()
        var draft = s.rules
        draft.total = 120            // looser
        draft.apps[0].limit = 10     // stricter
        draft.morning.isOn = false   // looser
        draft.apps.remove(at: 1)     // looser
        s.submit(draft, at: noon)
        XCTAssertEqual(s.rules.total, 60)
        XCTAssertEqual(s.rules.apps.first { $0.demoName == "A" }?.limit, 10)
        XCTAssertTrue(s.rules.morning.isOn)
        XCTAssertEqual(s.rules.apps.count, 2)

        s.advance(to: noon.addingTimeInterval(3599))
        XCTAssertEqual(s.rules.total, 60)
        XCTAssertTrue(s.advance(to: noon.addingTimeInterval(3600)))
        XCTAssertEqual(s.rules.total, 120)
        XCTAssertFalse(s.rules.morning.isOn)
        XCTAssertEqual(s.rules.apps.count, 1)
        XCTAssertNil(s.pending)
    }

    func testSavingTwiceKeepsTheFirstClockAndGoingBackCancels() {
        var s = state()
        let original = s.rules
        var draft = original
        draft.total = 120
        s.submit(draft, at: noon)
        s.submit(draft, at: noon.addingTimeInterval(900))
        XCTAssertEqual(s.pending?.appliesAt, noon.addingTimeInterval(3600))
        s.submit(original, at: noon.addingTimeInterval(1000))
        XCTAssertNil(s.pending)
    }

    func testRemovingOwnLimitIsLooser() {
        let r = state().rules
        var draft = r
        draft.apps[0].limit = nil
        XCTAssertTrue(r.loosens(to: draft))
        draft = r
        draft.apps[1].limit = 5
        XCTAssertFalse(r.loosens(to: draft))
    }

    func testShiftedWindowIsLooser() {
        let w = Window(isOn: true, start: 21 * 60, end: 6 * 60)
        XCTAssertTrue(Window(isOn: true, start: 20 * 60, end: 7 * 60).covers(w))
        XCTAssertFalse(Window(isOn: true, start: 22 * 60, end: 7 * 60).covers(w))
        XCTAssertFalse(Window(isOn: false, start: 20 * 60, end: 7 * 60).covers(w))
    }

    func testEditCannotResetAUsedUpLimit() {
        var s = state()
        s.reached = Reached(day: Snapshot.dayKey(noon), total: true, apps: [s.rules.apps[0].id])
        var draft = s.rules
        draft.total = 30
        draft.apps[0].limit = 5
        s.submit(draft, at: noon)
        XCTAssertTrue(s.reached.total)
        XCTAssertEqual(s.blockedApps(at: noon).count, 2)
    }

    // MARK: Plan

    private func day(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n - 1, to: noon)! }
    private var plan: Plan { Plan(from: 150, to: 30, days: 30, start: Calendar.current.startOfDay(for: noon)) }

    func testPlanShrinksEveryDayDownToTheGoal() {
        let totals = (1...30).map { plan.total(on: day($0)) }
        XCTAssertEqual(totals.first, 150)
        XCTAssertEqual(totals.last, 30)
        XCTAssertTrue(zip(totals, totals.dropFirst()).allSatisfy { $0 > $1 })
        XCTAssertEqual(plan.total(on: day(45)), 30)
        XCTAssertEqual(Plan.suggestedGoal(from: 150), 30)
        XCTAssertEqual(Plan.suggestedGoal(from: 20), 10)
        XCTAssertLessThan(Plan.suggestedGoal(from: 10), 10)
    }

    func testPlanStepsAtMidnightAndPullsAppLimitsDown() {
        var s = state()
        s.rules.total = 150
        s.rules.apps[0].limit = 140
        s.rules.plan = plan
        XCTAssertFalse(s.advance(to: noon))
        let midnight = Calendar.current.startOfDay(for: day(2))
        XCTAssertFalse(s.advance(to: midnight.addingTimeInterval(-1)))
        XCTAssertTrue(s.advance(to: midnight))
        XCTAssertEqual(s.rules.total, 146)
        XCTAssertFalse(s.advance(to: midnight.addingTimeInterval(60)))
        XCTAssertTrue(s.advance(to: day(15)))
        XCTAssertEqual(s.rules.apps[0].limit, s.rules.total)
    }

    func testFinishedPlanLeavesTheGoal() {
        var s = state()
        s.rules.total = 150
        s.rules.plan = plan
        s.advance(to: day(30))
        XCTAssertEqual(s.rules.total, 30)
        XCTAssertNotNil(s.rules.plan)
        XCTAssertTrue(s.advance(to: day(31)))
        XCTAssertNil(s.rules.plan)
        XCTAssertEqual(s.rules.total, 30)
    }

    func testStartingAPlanIsImmediateEndingItWaits() {
        var s = state()
        s.rules.total = 150
        var draft = s.rules
        draft.plan = plan
        s.submit(draft, at: noon)
        XCTAssertEqual(s.rules.plan, plan)
        XCTAssertNil(s.pending)

        draft.plan = nil
        s.submit(draft, at: noon)
        XCTAssertEqual(s.rules.plan, plan)
        s.advance(to: noon.addingTimeInterval(3599))
        XCTAssertNotNil(s.rules.plan)
        s.advance(to: noon.addingTimeInterval(3600))
        XCTAssertNil(s.rules.plan)
    }

    func testGentlerPlanWaitsSteeperDoesNot() {
        var rules = state().rules
        rules.total = 150
        rules.plan = plan
        var draft = rules
        draft.plan?.days = 60
        XCTAssertTrue(rules.loosens(to: draft))
        draft.plan = plan
        draft.plan?.to = 20
        XCTAssertFalse(rules.loosens(to: draft))
        // A higher start waits, but the plan itself counts from today.
        rules.plan = nil
        rules.total = 90
        draft = rules
        draft.total = 150
        draft.plan = plan
        XCTAssertEqual(rules.strictest(with: draft).total, 90)
        XCTAssertEqual(rules.strictest(with: draft).plan, plan)
    }

    func testRulesSavedBeforePlansStillLoad() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(state().rules)) as? [String: Any])
        json["plan"] = nil
        let rules = try JSONDecoder().decode(Rules.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(rules.total, 60)
        XCTAssertNil(rules.plan)
    }

    func testOvernightScheduleCrossesMidnight() throws {
        let interval = try XCTUnwrap(Enforcer.schedule(for: Window(isOn: true, start: 21 * 60, end: 6 * 60)).nextInterval)
        XCTAssertEqual(interval.duration, 9 * 3600, accuracy: 3601) // DST nights differ by an hour
    }
}

final class OpeningTests: XCTestCase {
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(windows: Bool) -> Snapshot {
        var s = Snapshot()
        s.rules = Rules(total: 60, apps: [AppRule(demoName: "A", limit: 5), AppRule(demoName: "B")])
        s.rules.morning.isOn = windows
        s.rules.evening.isOn = windows
        return s
    }

    func testEveningRunsIntoMorning() {
        XCTAssertEqual(snapshot(windows: true).opens(after: at(20, 22)), at(21, 9))
    }

    func testAUsedUpLimitOpensOnceNoClosedHoursFollow() {
        for windows in [true, false] {
            var s = snapshot(windows: windows)
            s.reached = Reached(day: Snapshot.dayKey(at(20, 16)), apps: [s.rules.apps[0].id])
            XCTAssertEqual(s.opens(s.rules.apps[0], after: at(20, 16)), windows ? at(21, 9) : at(21, 0))
            XCTAssertNil(s.opens(s.rules.apps[1], after: at(20, 16)))
            XCTAssertNil(s.opens(after: at(20, 16)))
        }
    }

    func testNextClosing() {
        XCTAssertEqual(snapshot(windows: true).nextClosing(after: at(20, 16)), at(20, 21))
        XCTAssertNil(snapshot(windows: false).nextClosing(after: at(20, 16)))
    }
}

final class UsageTests: XCTestCase {
    func testOnlyLimitedAppsCount() {
        let a = UUID(), b = UUID()
        let usage = Usage(
            seconds: ["com.a": 90, "com.b": 100, "com.gergokondor.moor": 6000],
            limited: [a: "com.A", b: "com.b"]
        )
        XCTAssertEqual(usage.total, 3)
        XCTAssertEqual(usage.apps, [a: 1, b: 1])
    }
}

final class AppRowTests: XCTestCase {
    private let tiktok = SocialApp.all[0], instagram = SocialApp.all[1]

    func testInstalledAppsAreListedAndRemembered() {
        let saved = [AppRule(demoName: "TikTok", limit: 15).marked(tiktok), AppRule(demoName: "Chess")]
        let installed = [InstalledApp(app: tiktok), InstalledApp(app: instagram)]
        let on = AppRow.list(installed: installed, draft: saved, saved: saved)
        XCTAssertEqual(on.map(\.isOn), [true, false, true])
        XCTAssertEqual(on.map { $0.rule.demoName }, ["TikTok", "Instagram", "Chess"])
        // Switched off but not saved yet: the row and its limit stay, so switching back changes nothing.
        let off = AppRow.list(installed: installed, draft: [], saved: saved)
        XCTAssertEqual(off.map(\.isOn), [false, false, false])
        XCTAssertEqual(off[0].rule, saved[0])
    }

    func testWithoutTheInstalledListTheClassicsHaveToBePicked() {
        let rows = AppRow.list(installed: nil, draft: [], saved: [])
        XCTAssertEqual(rows.map { $0.social?.name }, ["TikTok", "Instagram", "Facebook", "X", "Reddit"])
        XCTAssertTrue(rows.allSatisfy { $0.needsPicking && !$0.isOn })
    }

    func testRulesSavedBeforeTheListStillLoad() throws {
        let old = Data(#"{"id":"6B1B36BB-7C1C-4A51-9E1B-0C7B54E2A111","demoName":"A","limit":20}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(AppRule.self, from: old).social)
    }
}

private extension AppRule {
    func marked(_ app: SocialApp) -> AppRule {
        var copy = self
        copy.social = app.id
        return copy
    }
}

final class LanguageTests: XCTestCase {
    func testEnglishIsTheBaseAndHungarianIsComplete() throws {
        XCTAssertEqual(Bundle.main.developmentLocalization, "en")
        func table(_ language: String) throws -> [String: String] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language))
            return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        }
        let en = try table("en"), hu = try table("hu")
        XCTAssertEqual(Set(en.keys), Set(hu.keys))
        XCTAssertEqual(hu["Request unlock"], "Feloldás kérése")
    }
}
