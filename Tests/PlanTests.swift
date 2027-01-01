import XCTest
@testable import SoupOfTheDay

final class PlanTests: XCTestCase {
    /// Friday, January 15, 2027.
    private let today = Day(year: 2027, month: 1, day: 15)
    private func at(_ hour: Double, _ offset: Int = 0) -> Date { today.adding(offset).date(atMinute: Int(hour * 60)) }
    private func span(_ from: Double, _ to: Double, _ offset: Int = 0) -> DateInterval {
        DateInterval(start: at(from, offset), end: at(to, offset))
    }

    private func task(_ title: String, due: Int? = nil, minutes: Int = 15, kind: Kind = .personal) -> SoupTask {
        var task = SoupTask(title: title, made: at(8))
        task.due = due.map { today.adding($0) }
        task.guess = minutes
        task.kind = kind
        return task
    }

    private func kitchen(_ tasks: SoupTask...) -> Kitchen {
        var kitchen = Kitchen(now: at(8))
        kitchen.tasks = tasks
        return kitchen
    }

    // MARK: Free time

    func testFreeTimeLeavesOutEventsBlockOutsAndABuffer() {
        var kitchen = kitchen()
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today, now: at(8), busy: []), 408)
        kitchen.plan.blocks = [BlockOut(day: today, hours: Hours(start: 720, end: 780))]
        // Overlapping events count once.
        let busy = [span(10, 11), span(10.5, 12)]
        XCTAssertEqual(kitchen.openings(.work, on: today, now: at(8), busy: busy), [span(9, 10), span(13, 17)])
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today, now: at(8), busy: busy), 255)
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today, now: at(16), busy: busy), 51)
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today, now: at(18), busy: busy), 0)
    }

    func testWeekendsHaveNoWorkTime() {
        let kitchen = kitchen()
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today.adding(1), now: at(8), busy: []), 0)
        XCTAssertEqual(kitchen.freeMinutes(.personal, on: today.adding(1), now: at(8), busy: []), 178)
        XCTAssertEqual(kitchen.freeMinutes(.work, on: today.adding(3), now: at(8), busy: []), 408)
    }

    func testWeeklyBlockOutsRepeat() {
        let once = BlockOut(day: today, hours: Hours(start: 0, end: 60))
        var weekly = once
        weekly.isWeekly = true
        XCTAssertFalse(once.covers(today.adding(7)))
        XCTAssertTrue(weekly.covers(today.adding(14)))
        XCTAssertFalse(weekly.covers(today.adding(3)))
        XCTAssertFalse(weekly.covers(today.adding(-7)))
    }

    func testOverlappingHoursAreCountedOnce() {
        var kitchen = kitchen()
        kitchen.plan.personal = Hours(start: 540, end: 1020)
        XCTAssertEqual(kitchen.freeMinutes(on: today, now: at(8), busy: []), 408)
    }

    func testTimeOffIsNotFree() {
        var kitchen = kitchen()
        kitchen.offUntil = at(13)
        XCTAssertEqual(kitchen.openings(.work, on: today, now: at(8), busy: []), [span(13, 17)])
    }

    // MARK: Overload

    func testWarnsOnlyWhenADeadlineDoesNotFit() {
        XCTAssertNil(kitchen(task("a", due: 0, minutes: 120), task("no date", minutes: 900)).overload(now: at(8), busy: []))
        let found = kitchen(task("a", due: 0, minutes: 120), task("b", due: 0, minutes: 100)).overload(now: at(8), busy: [])
        XCTAssertEqual(found?.over, 42)
        XCTAssertEqual(found?.task.title, "a")
        XCTAssertEqual(found?.due, today)
    }

    func testEarlierWorkCountsAgainstLaterDeadlines() {
        // 408 minutes on Friday and 408 on Monday.
        let kitchen = kitchen(task("a", due: 0, minutes: 400, kind: .work), task("b", due: 3, minutes: 450, kind: .work))
        XCTAssertEqual(kitchen.overload(now: at(8), busy: [])?.over, 34)
        XCTAssertEqual(kitchen.overload(now: at(8), busy: [])?.due, today.adding(3))
    }

    func testTimeAlreadySpentCounts() {
        var long = task("a", due: 0, minutes: 200)
        XCTAssertNotNil(kitchen(long).overload(now: at(8), busy: []))
        long.spent = 60 * 60
        XCTAssertNil(kitchen(long).overload(now: at(8), busy: []))
    }

    // MARK: Today's plan

    func testTasksGoIntoGapsThatFit() {
        let kitchen = kitchen(task("long", due: 0, minutes: 90, kind: .work), task("short", minutes: 30, kind: .work),
                              task("impossible", due: 0, minutes: 400))
        let outlook = kitchen.outlook(now: at(9), busy: [span(10, 11)])
        XCTAssertEqual(outlook.slots.map(\.title), ["short", "Busy", "long"])
        XCTAssertEqual(outlook.slots.map(\.time.start), [at(9), at(10), at(11)])
        XCTAssertEqual(outlook.late.map(\.title), ["impossible"])
    }

    // MARK: Notifications

    private func ids(_ kitchen: Kitchen, _ now: Date, busy: [DateInterval] = [], expires: Date? = nil) -> [String] {
        kitchen.notices(now: now, busy: busy, expires: expires).map(\.id)
    }

    func testRemindersRepeatDailyAndNameTheTask() {
        var kitchen = kitchen(task("a"))
        kitchen.plan.reminders = [540, 780]
        let found = kitchen.notices(now: at(8), busy: [], expires: nil)
        XCTAssertEqual(found.map(\.when), [.daily(540), .daily(780), .daily(1230)])
        XCTAssertEqual(found[0].body, "a")
        XCTAssertEqual(found[0].taskID, kitchen.tasks[0].id)
    }

    func testNudgesOnlyInRealGaps() {
        var kitchen = kitchen(task("quick", minutes: 20, kind: .work))
        kitchen.plan.reminders = []
        kitchen.plan.reviewAt = nil
        XCTAssertEqual(ids(kitchen, at(8)), [], "An empty calendar has no gaps")
        let busy = [span(9, 10), span(10.25, 11), span(11.5, 12), span(14, 15), span(16, 16.5)]
        let found = kitchen.notices(now: at(8), busy: busy, expires: nil)
        // 10:00 is too short, 12:00 is too soon after 11:00, and a day has two at most.
        XCTAssertEqual(found.map(\.when), [.at(at(11)), .at(at(15))])
        XCTAssertEqual(found.first?.body, "“quick” fits.")
        kitchen.plan.nudgesInGaps = false
        XCTAssertEqual(ids(kitchen, at(8), busy: busy), [])
    }

    func testWarnsWhenTheDayFallsBehind() {
        // 178 free minutes this evening, and 170 needed: fine until the evening is under way.
        var kitchen = kitchen(task("a", due: 0, minutes: 170))
        kitchen.plan.reminders = []
        kitchen.plan.reviewAt = nil
        let found = kitchen.notices(now: at(12), busy: [], expires: nil).filter { $0.id == "behind" }
        XCTAssertEqual(found.map(\.when), [.at(at(18))])
    }

    func testTimeOffSilencesEverythingUntilItEnds() {
        var kitchen = kitchen(task("a", due: 0, minutes: 500), task("b", minutes: 5, kind: .work))
        kitchen.plan.reminders = Array(stride(from: 480, to: 1200, by: 60))
        kitchen.offUntil = at(0, 2)
        let found = kitchen.notices(now: at(8), busy: [span(9, 10), span(9, 10, 3)], expires: at(12, 2))
        XCTAssertFalse(found.isEmpty)
        XCTAssertLessThanOrEqual(found.count, 64)
        for notice in found {
            guard case .at(let date) = notice.when else { return XCTFail("\(notice.id) would repeat during time off") }
            XCTAssertGreaterThan(date, at(0, 2))
        }
    }

    func testNeverMoreThanIOSAllows() {
        var kitchen = kitchen(task("a", due: 0, minutes: 500), task("b", minutes: 5, kind: .work), task("c", minutes: 5))
        kitchen.plan.reminders = Array(stride(from: 0, to: 1440, by: 60))
        let busy = (0..<5).flatMap { day in stride(from: 9.0, to: 20, by: 1).map { span($0, $0 + 0.5, day) } }
        let found = kitchen.notices(now: at(8), busy: busy, expires: at(12, 5))
        XCTAssertEqual(found.filter { $0.id.hasPrefix("reminder") }.count, 12)
        XCTAssertLessThanOrEqual(found.count, 25)
        XCTAssertEqual(Set(found.map(\.id)).count, found.count)
        XCTAssertTrue(found.contains { $0.id == "renew" && $0.when == .at(at(10, 4)) })
    }

    // MARK: Saving

    func testPlanSurvivesSavingAndOldFilesGetTheUsualHours() throws {
        var kitchen = kitchen(task("a"))
        kitchen.plan.reviewAt = nil
        kitchen.plan.helpers = [Helper(name: "Jordan", kind: .work)]
        kitchen.plan.blocks = [BlockOut(name: "Gym", day: today, hours: Hours(start: 1, end: 2), isWeekly: true)]
        kitchen.offUntil = at(12)
        XCTAssertEqual(try KitchenStore.decode(KitchenStore.encode(kitchen)), kitchen)
        let old = #"{"version":1,"tasks":[],"pot":{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FE","day":"2027-01-15","items":[]},"book":[]}"#
        XCTAssertEqual(try KitchenStore.decode(Data(old.utf8)).plan, Plan())
    }

    @MainActor
    func testNotificationButtonsWork() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let model = KitchenModel(store: KitchenStore(directory: directory, isShared: false))
        XCTAssertTrue(model.add(task("a"), to: nil))
        let id = model.kitchen.tasks[0].id
        await model.handle(.start, taskID: id)
        XCTAssertEqual(model.kitchen.run?.taskID, id)
        await model.handle(.stop, taskID: id)
        XCTAssertNil(model.kitchen.run)
        await model.handle(.skip, taskID: id)
        XCTAssertEqual(model.kitchen.task(id)?.skips, 1)
        await model.handle(.done, taskID: id)
        XCTAssertEqual(model.kitchen.pot.items.map(\.title), ["a"])
        await model.handle(.done, taskID: id)
        XCTAssertEqual(model.kitchen.pot.items.count, 1, "A second tap changes nothing")
        try FileManager.default.removeItem(at: directory)
    }
}
