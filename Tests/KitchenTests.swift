import XCTest
@testable import SoupOfTheDay

final class KitchenTests: XCTestCase {
    /// Friday, January 15, 2027, at 10 in the morning.
    private let today = Day(year: 2027, month: 1, day: 15)
    private var now: Date { today.date(atMinute: 600) }
    private func later(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * 60) }

    private func task(_ title: String, due: Int? = nil, weight: Weight = .should, guess: Int? = 15) -> SoupTask {
        var task = SoupTask(title: title, made: now)
        task.due = due.map { today.adding($0) }
        task.weight = weight
        task.guess = guess
        return task
    }

    private func kitchen(_ tasks: SoupTask...) -> Kitchen {
        var kitchen = Kitchen(now: now)
        kitchen.tasks = tasks
        return kitchen
    }

    private func order(_ kitchen: Kitchen, quick: Bool = false) -> [String] {
        kitchen.ranked(now: now, quick: quick).map(\.title)
    }

    // MARK: Days

    func testDaysCountAcrossMonthsAndClockChanges() {
        XCTAssertEqual(today.adding(17), Day(year: 2027, month: 2, day: 1))
        XCTAssertEqual(Day(year: 2027, month: 3, day: 15).days(after: Day(year: 2027, month: 3, day: 13)), 2)
        XCTAssertEqual(Day(today.start()), today)
        XCTAssertLessThan(Day(year: 2026, month: 12, day: 31), today)
    }

    // MARK: Ranking

    func testDeadlinesBeatImportanceAndImportanceBreaksTies() {
        let kitchen = kitchen(
            task("must, no date", weight: .must), task("tomorrow", due: 1), task("nice, today", due: 0, weight: .nice),
            task("overdue must", due: -3, weight: .must), task("next month", due: 30)
        )
        // Tomorrow and today tie on points, so the earlier date wins.
        XCTAssertEqual(order(kitchen), ["overdue must", "nice, today", "tomorrow", "must, no date", "next month"])
    }

    func testLongTasksComeUpSooner() {
        let long = task("long", due: 3, guess: 240), short = task("short", due: 3)
        let kitchen = kitchen(short, long)
        XCTAssertEqual(kitchen.score(long, now: now), 70)
        XCTAssertEqual(kitchen.score(short, now: now), 50)
        XCTAssertEqual(order(kitchen), ["long", "short"])
    }

    func testOlderUndatedTasksSlowlyRise() {
        var old = task("old")
        old.made = now.addingTimeInterval(-40 * 86400)
        XCTAssertEqual(kitchen().score(old, now: now), 40)
        XCTAssertEqual(order(kitchen(task("new"), old)), ["old", "new"])
    }

    func testFifteenMinutesShowsOnlyWhatFits() {
        XCTAssertEqual(order(kitchen(task("big", due: 0, guess: 60), task("small", guess: 5)), quick: true), ["small"])
    }

    func testPinnedAndRunningTasksComeFirst() {
        let a = task("a", due: 0), b = task("b"), c = task("c")
        var kitchen = kitchen(a, b, c)
        kitchen.pin(b.id, now: now)
        XCTAssertEqual(order(kitchen).first, "b")
        kitchen.start(c.id, now: now)
        XCTAssertEqual(order(kitchen), ["c", "b", "a"])
    }

    func testHiddenTasksReturnOnTime() {
        let a = task("a")
        var kitchen = kitchen(a)
        kitchen.hide(a.id, until: later(180), now: now)
        XCTAssertEqual(order(kitchen), [])
        XCTAssertEqual(kitchen.nextChange(after: now), later(180))
        XCTAssertEqual(kitchen.ranked(now: later(180)).count, 1)
        XCTAssertEqual(kitchen.task(a.id)?.skips, 1)
    }

    // MARK: Timing

    func testTimerKeepsTimeAcrossStops() {
        let a = task("Call Mom")
        var kitchen = kitchen(a)
        kitchen.start(a.id, now: now)
        kitchen.stop(now: later(10))
        kitchen.start(a.id, now: later(60))
        let outcome = kitchen.finish(a.id, now: later(65))
        XCTAssertEqual(outcome?.item.minutes, 15)
        XCTAssertNil(outcome?.doubtful)
        XCTAssertEqual(kitchen.history["call mom"], [15])
        XCTAssertNil(kitchen.run)
        XCTAssertEqual(kitchen.pot.items.map(\.title), ["Call Mom"])
    }

    func testStartingAnotherTaskStopsTheFirst() {
        let a = task("a"), b = task("b")
        var kitchen = kitchen(a, b)
        kitchen.start(a.id, now: now)
        kitchen.start(b.id, now: later(5))
        XCTAssertEqual(kitchen.task(a.id)?.spent, 300)
        XCTAssertEqual(kitchen.run?.taskID, b.id)
    }

    func testEstimatesLearnFromRealTimes() {
        var kitchen = kitchen()
        kitchen.history["walk the dog"] = [30, 30]
        XCTAssertEqual(kitchen.estimate(task("Walk the dog ", guess: 15)), 25)
        XCTAssertEqual(kitchen.estimate(task("Walk the dog", guess: nil)), 30)
        XCTAssertEqual(kitchen.estimate(task("Something new", guess: nil)), 15)
    }

    func testForgottenTimerIsNotLearned() {
        let a = task("a")
        var kitchen = kitchen(a)
        kitchen.start(a.id, now: now)
        let outcome = kitchen.finish(a.id, now: later(600))
        XCTAssertEqual(outcome?.doubtful, 600)
        XCTAssertNil(outcome?.item.minutes)
        XCTAssertNil(kitchen.history["a"])
        kitchen.fixTime(of: outcome!.item.id, to: 20)
        XCTAssertEqual(kitchen.history["a"], [20])
    }

    func testFixingATimeReplacesIt() {
        let a = task("a")
        var kitchen = kitchen(a)
        kitchen.history["a"] = [12]
        kitchen.start(a.id, now: now)
        let item = kitchen.finish(a.id, now: later(30))!.item
        kitchen.serve(now: later(31))
        kitchen.fixTime(of: item.id, to: 9)
        XCTAssertEqual(kitchen.history["a"], [12, 9])
        XCTAssertEqual(kitchen.book.first?.items.first?.minutes, 9)
    }

    func testFinishingWithoutStartingRecordsNoTime() {
        let a = task("a")
        var kitchen = kitchen(a)
        XCTAssertNil(kitchen.finish(a.id, now: now)?.item.minutes)
        XCTAssertTrue(kitchen.history.isEmpty)
        XCTAssertEqual(kitchen.pot.items.count, 1)
    }

    // MARK: Repeating

    func testWeeklyTaskKeepsItsWeekday() {
        var weekly = task("plants", due: -2)
        weekly.repeats = .weekly
        weekly.anchor = weekly.due
        var kitchen = kitchen(weekly)
        _ = kitchen.finish(weekly.id, now: now)
        XCTAssertEqual(kitchen.tasks.first?.due, today.adding(5))
        XCTAssertEqual(order(kitchen), [])
    }

    func testFinishingEarlySkipsThatTurn() {
        XCTAssertEqual(Repeats.weekly.next(after: today.adding(2), today: today, anchor: today.adding(2)), today.adding(9))
        XCTAssertEqual(Repeats.daily.next(after: today.adding(-4), today: today, anchor: today.adding(-4)), today.adding(1))
    }

    func testMonthlyOnThe31stReturnsToThe31st() {
        let anchor = Day(year: 2027, month: 1, day: 31)
        let february = Repeats.monthly.next(after: anchor, today: anchor, anchor: anchor)!
        XCTAssertEqual(february, Day(year: 2027, month: 2, day: 28))
        XCTAssertEqual(Repeats.monthly.next(after: february, today: february, anchor: anchor), Day(year: 2027, month: 3, day: 31))
    }

    // MARK: Putting off

    func testShrinkingPutsTheStepFirst() {
        let big = task("Plan the party", due: 5, weight: .must, guess: 120)
        var kitchen = kitchen(task("urgent", due: 0), big)
        kitchen.shrink(big.id, to: "List guests", now: now)
        XCTAssertEqual(order(kitchen).first, "List guests")
        XCTAssertNotNil(kitchen.task(big.id))
    }

    // MARK: Soup

    func testSoupIsServedWhenTheDayChanges() {
        let a = task("a")
        var kitchen = kitchen(a)
        _ = kitchen.finish(a.id, now: now)
        kitchen.rollOver(now: later(60))
        XCTAssertTrue(kitchen.book.isEmpty)
        kitchen.rollOver(now: today.adding(1).start())
        XCTAssertEqual(kitchen.book.map(\.day), [today])
        XCTAssertTrue(kitchen.pot.items.isEmpty)
        kitchen.rollOver(now: today.adding(2).start())
        XCTAssertEqual(kitchen.book.count, 1, "A day with nothing finished is never recorded")
    }

    func testSoupNames() {
        func name(_ items: [Ingredient]) -> String {
            Soup(day: today, items: items.map { Finished(title: "", ingredient: $0, at: now) }).name
        }
        XCTAssertEqual(name([.carrot]), "Carrot soup")
        XCTAssertEqual(name([.carrot, .onion, .onion]), "Onion and carrot soup")
        XCTAssertEqual(name([.carrot, .onion, .herb, .potato, .potato]), "Farmhouse potato soup")
    }

    // MARK: Saving

    private func temporaryStore() throws -> KitchenStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return KitchenStore(directory: directory, isShared: false)
    }

    func testEverythingSurvivesSaving() throws {
        var full = task("Chop carrots", due: 2, weight: .must)
        full.repeats = .monthly
        full.anchor = full.due
        full.reminder = ReminderLink(id: "r", listID: "l", listName: "Home", repeats: true, canEdit: false)
        full.hiddenUntil = later(5)
        full.spent = 90
        full.dueMinute = 540
        var kitchen = kitchen(full)
        kitchen.pot.items = [Finished(title: "x", ingredient: .onion, minutes: 3, at: now)]
        kitchen.book = [Soup(day: today.adding(-1))]
        kitchen.parked = ["p": task("parked")]
        kitchen.history = ["x": [1, 2]]
        kitchen.run = Run(taskID: full.id, startedAt: now)
        kitchen.pinned = full.id
        kitchen.listUses = ["l": .work]
        kitchen.saveTo = "l"
        let store = try temporaryStore()
        XCTAssertNil(try store.load())
        try store.save(kitchen)
        XCTAssertEqual(try store.load(), kitchen)
    }

    func testOlderFilesStillOpen() throws {
        let json = #"{"version":1,"tasks":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"Old","made":0}],"pot":{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FE","day":"2027-01-15","items":[]},"book":[]}"#
        XCTAssertEqual(try KitchenStore.decode(Data(json.utf8)).tasks.first?.title, "Old")
    }

    func testNewerOrBrokenFilesAreRefused() {
        XCTAssertThrowsError(try KitchenStore.decode(Data(#"{"version":99}"#.utf8))) { XCTAssertTrue($0 is StoreProblem) }
        XCTAssertThrowsError(try KitchenStore.decode(Data("{}".utf8)))
    }

    func testInstallTestTaskIsBroughtOver() throws {
        let store = try temporaryStore()
        try Data(#"{"title":"From the test","savedAt":800000000}"#.utf8).write(to: store.directory.appendingPathComponent("task.json"))
        XCTAssertEqual(try store.load()?.tasks.map(\.title), ["From the test"])
    }

    @MainActor
    func testUnreadableFileIsNeverOverwritten() throws {
        let store = try temporaryStore()
        let broken = Data("not a backup".utf8)
        try broken.write(to: store.fileURL)
        let model = KitchenModel(store: store)
        XCTAssertNotNil(model.loadProblem)
        model.tick()
        _ = model.add(task("new"), to: nil)
        XCTAssertEqual(try Data(contentsOf: store.fileURL), broken)
        model.startFresh()
        XCTAssertNil(model.loadProblem)
        let files = try FileManager.default.contentsOfDirectory(at: store.directory, includingPropertiesForKeys: nil)
        XCTAssertTrue(files.contains { (try? Data(contentsOf: $0)) == broken })
    }

    @MainActor
    func testBackupRestoresAndBadFilesChangeNothing() throws {
        let model = KitchenModel(store: try temporaryStore())
        XCTAssertTrue(model.add(task("keep me"), to: nil))
        let backup = try model.backup()
        model.delete(model.kitchen.tasks[0])
        XCTAssertTrue(model.kitchen.tasks.isEmpty)
        model.restore(Data("{}".utf8))
        XCTAssertNotNil(model.problem)
        XCTAssertTrue(model.kitchen.tasks.isEmpty)
        model.restore(backup)
        XCTAssertEqual(model.kitchen.tasks.map(\.title), ["keep me"])
        XCTAssertEqual(try model.store.load()?.tasks.map(\.title), ["keep me"])
    }

    @MainActor
    func testUndoPutsAFinishedTaskBack() throws {
        let model = KitchenModel(store: try temporaryStore())
        _ = model.add(task("a"), to: nil)
        let before = model.kitchen
        model.finish(model.kitchen.tasks[0])
        XCTAssertEqual(model.kitchen.pot.items.count, 1)
        model.undoLast()
        XCTAssertEqual(model.kitchen, before)
    }

    // MARK: Reminders

    private func reminder(
        _ id: String, _ title: String, due: Int? = nil, hour: Int? = nil, importance: Importance = .none,
        repeats: Bool = false, list: String = "home"
    ) -> AppleTask {
        let day = due.map { today.adding($0) }
        return AppleTask(
            id: id, title: title,
            due: day.map { DateComponents(year: $0.year, month: $0.month, day: $0.day, hour: hour, minute: hour.map { _ in 0 }) },
            importance: importance, isRepeating: repeats, listID: list, listName: list, canEdit: true, created: nil
        )
    }

    func testRemindersJoinTheRankingAndKeepWhatTheAppKnows() {
        var kitchen = kitchen(task("mine"))
        kitchen.sync(with: [reminder("1", "Pay rent", due: 0, hour: 9, importance: .high)], now: now)
        XCTAssertEqual(order(kitchen), ["Pay rent", "mine"])
        var linked = kitchen.tasks[1]
        XCTAssertEqual(linked.weight, .must)
        XCTAssertEqual(linked.dueMinute, 540)
        linked.guess = 45
        kitchen.replace(linked)

        // It leaves the list, then comes back renamed.
        kitchen.sync(with: [], now: now)
        XCTAssertEqual(order(kitchen), ["mine"])
        kitchen.sync(with: [reminder("1", "Pay the rent", due: 1)], now: now)
        XCTAssertEqual(kitchen.tasks.last?.guess, 45)
        XCTAssertEqual(kitchen.tasks.last?.title, "Pay the rent")
        XCTAssertEqual(kitchen.tasks.count, 2)
    }

    func testSyncingTwiceChangesNothing() {
        var kitchen = kitchen(task("mine"))
        let found = [reminder("1", "a", due: 2, repeats: true), reminder("2", "b")]
        kitchen.sync(with: found, now: now)
        let once = kitchen
        kitchen.sync(with: found, now: now)
        XCTAssertEqual(kitchen, once)
    }

    func testListsCanBeWorkOrOff() {
        var kitchen = kitchen()
        kitchen.listUses = ["office": .work, "groceries": .off]
        kitchen.sync(with: [reminder("1", "a", list: "office"), reminder("2", "b", list: "groceries")], now: now)
        XCTAssertEqual(kitchen.tasks.map(\.title), ["a"])
        XCTAssertEqual(kitchen.tasks[0].kind, .work)
    }

    func testRepeatingReminderWaitsForItsNextDay() {
        var kitchen = kitchen()
        kitchen.sync(with: [reminder("1", "vitamins", due: 0, repeats: true)], now: now)
        XCTAssertEqual(order(kitchen), ["vitamins"])
        _ = kitchen.finish(kitchen.tasks[0].id, now: now)
        kitchen.sync(with: [reminder("1", "vitamins", due: 1, repeats: true)], now: now)
        XCTAssertEqual(order(kitchen), [])
        XCTAssertEqual(kitchen.ranked(now: today.adding(1).start()).count, 1)
    }

    func testReminderLetGoStaysAwayUntilBroughtBack() {
        var kitchen = kitchen()
        let found = [reminder("1", "a")]
        kitchen.sync(with: found, now: now)
        let id = kitchen.tasks[0].id
        kitchen.letGo(id, now: now)
        kitchen.sync(with: found, now: now)
        XCTAssertEqual(order(kitchen), [])
        kitchen.bringBack(id)
        XCTAssertEqual(order(kitchen), ["a"])
    }

    func testOnlyRealChangesAreSentToReminders() {
        var old = task("a", due: 1)
        old.dueMinute = 540
        var new = old
        new.guess = 99
        XCTAssertTrue(TaskEdit(from: old, to: new).isEmpty)
        new.due = today.adding(2)
        XCTAssertEqual(TaskEdit(from: old, to: new), TaskEdit(due: .set(today.adding(2).date(atMinute: 540), hasTime: true)))
        new = old
        new.due = nil
        new.dueMinute = nil
        new.weight = .must
        XCTAssertEqual(TaskEdit(from: old, to: new), TaskEdit(importance: .high, due: .clear))
        XCTAssertEqual(TaskEdit(from: nil, to: task("b")), TaskEdit(title: "b"))
    }
}
