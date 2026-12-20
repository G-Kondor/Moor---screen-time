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

    func testOvernightScheduleCrossesMidnight() throws {
        let interval = try XCTUnwrap(Enforcer.schedule(for: Window(isOn: true, start: 21 * 60, end: 6 * 60)).nextInterval)
        XCTAssertEqual(interval.duration, 9 * 3600, accuracy: 3601) // DST nights differ by an hour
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
