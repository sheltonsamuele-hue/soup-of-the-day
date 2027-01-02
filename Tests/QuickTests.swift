import SwiftUI
import XCTest
@testable import SoupOfTheDay

final class QuickTests: XCTestCase {
    /// Friday, January 15, 2027, at 10 in the morning.
    private let today = Day(year: 2027, month: 1, day: 15)
    private var now: Date { today.date(atMinute: 600) }

    private func check(
        _ text: String, _ title: String, due: Int? = nil, at minute: Int? = nil, takes guess: Int? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let task = QuickTask.read(text, now: now)
        XCTAssertEqual(task.title, title, file: file, line: line)
        XCTAssertEqual(task.due, due.map { today.adding($0) }, text, file: file, line: line)
        XCTAssertEqual(task.dueMinute, minute, text, file: file, line: line)
        XCTAssertEqual(task.guess, guess, text, file: file, line: line)
    }

    // MARK: Spoken tasks

    func testReadsDays() {
        check("call the dentist", "Call the dentist")
        check("Call the dentist tomorrow.", "Call the dentist", due: 1)
        check("remind me to put the bins out tonight", "Put the bins out", due: 0)
        check("pay rent by Monday", "Pay rent", due: 3)
        check("pay rent Friday", "Pay rent", due: 7)
        check("pay rent this Saturday morning", "Pay rent", due: 1)
        check("pay rent next Monday", "Pay rent", due: 3)
        check("pay rent next Saturday", "Pay rent", due: 8)
        check("water the plants in 3 days", "Water the plants", due: 3)
        check("water the plants in two weeks", "Water the plants", due: 14)
        check("water the plants in a month", "Water the plants", due: 31)
        check("renew my passport on March 1st", "Renew my passport", due: 45)
        check("renew my passport January 2", "Renew my passport", due: 352)
    }

    func testReadsTimes() {
        check("call the dentist tomorrow at 3", "Call the dentist", due: 1, at: 900)
        check("call the dentist at 3:30 PM tomorrow", "Call the dentist", due: 1, at: 930)
        check("call the dentist at 3 p.m.", "Call the dentist", due: 0, at: 900)
        check("call the dentist at 9", "Call the dentist", due: 1, at: 540)
        check("call mom at 9 tonight", "Call mom", due: 0, at: 1260)
        check("feed the cat tomorrow morning at 7", "Feed the cat", due: 1, at: 420)
        check("call mom at noon", "Call mom", due: 0, at: 720)
        check("call mom at 12 a.m. tomorrow", "Call mom", due: 1, at: 0)
    }

    func testReadsHowLongItTakes() {
        check("clean the garage Saturday takes 2 hours", "Clean the garage", due: 1, takes: 120)
        check("sort the mail, takes about fifteen minutes", "Sort the mail", takes: 15)
        check("sort the mail takes half an hour", "Sort the mail", takes: 30)
        check("sort the mail takes an hour", "Sort the mail", takes: 60)
    }

    func testLeavesUnsurePartsInTheTitle() {
        for title in [
            "Tomorrow", "Pack lunch for tomorrow", "Plan Black Friday", "Email Sam about Friday", "Water the plants every Monday",
            "Book the room for 2 hours", "Meet at 25", "Plan February 30", "Look at 5 houses", "Read the last Friday",
            "Finish before tomorrow", "March 3",
        ] { check(title, title) }
    }

    // MARK: Siri

    @MainActor
    private func model() throws -> KitchenModel {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return KitchenModel(store: KitchenStore(directory: directory, isShared: false))
    }

    @MainActor
    func testSiriRunsTheWholeDay() async throws {
        let model = try model()
        var reply = try await model.tellNext()
        XCTAssertEqual(reply, "Nothing left to cook.")
        reply = try await model.addSpoken("call the dentist tomorrow")
        XCTAssertEqual(reply, "Added “Call the dentist”, due tomorrow.")
        reply = try await model.addSpoken("read a book")
        XCTAssertEqual(reply, "Added “Read a book”.")
        XCTAssertNil(model.toast)
        reply = try await model.tellNext()
        XCTAssertEqual(reply, "“Call the dentist”. Due tomorrow. No time guess yet.")
        reply = try await model.finishStarted()
        XCTAssertEqual(reply, "You haven’t started a task. Next is “Call the dentist”.")
        XCTAssertEqual(model.kitchen.tasks.count, 2, "Nothing is checked off by guessing")
        reply = try await model.startNext()
        XCTAssertEqual(reply, "Started “Call the dentist”.")
        reply = try await model.tellNext()
        XCTAssertEqual(reply, "You’re working on “Call the dentist”.")
        reply = try await model.finishStarted()
        XCTAssertEqual(reply, "“Call the dentist” is done. Next is “Read a book”.")
        reply = try await model.skipCurrent()
        XCTAssertTrue(reply.hasPrefix("“Read a book” will be back "), reply)
        XCTAssertTrue(reply.hasSuffix(" Nothing left to cook."), reply)
        reply = try await model.rest(.tomorrow)
        XCTAssertTrue(model.kitchen.isOff(at: .now))
        reply = try await model.tellNext()
        XCTAssertTrue(reply.hasPrefix("You’re on time off."), reply)
        let saved = try XCTUnwrap(model.store.load())
        XCTAssertEqual(saved.tasks.map(\.title), ["Read a book"])
        XCTAssertEqual(saved.pot.items.map(\.title), ["Call the dentist"])
        XCTAssertTrue(saved.isOff(at: .now))
    }

    @MainActor
    func testSpokenTasksDoNotChangeWhereNewTasksGo() async throws {
        let model = try model()
        XCTAssertTrue(model.add(SoupTask(title: "a", made: now), to: nil))
        var kitchen = model.kitchen
        kitchen.saveTo = "a list that isn't loaded"
        try model.store.save(kitchen)
        model.load()
        _ = try await model.addSpoken("b")
        XCTAssertEqual(model.kitchen.tasks.map(\.title), ["a", "B"])
        XCTAssertEqual(model.kitchen.saveTo, "a list that isn't loaded")
    }

    @MainActor
    func testUnreadableTasksAreNeverReplacedBySiri() async throws {
        let model = try model()
        try Data("broken".utf8).write(to: model.store.fileURL)
        model.load()
        do {
            _ = try await model.addSpoken("a")
            XCTFail("Should have said there's a problem")
        } catch {}
        XCTAssertEqual(try Data(contentsOf: model.store.fileURL), Data("broken".utf8))
    }

    // MARK: Widget

    func testWidgetFollowsTheDay() {
        var kitchen = Kitchen(now: now)
        XCTAssertNil(TaskEntry(kitchen, at: now).taskID)
        var task = SoupTask(title: "a", made: now)
        task.hiddenUntil = now.addingTimeInterval(3600)
        kitchen.tasks = [task, SoupTask(title: "b", made: now)]
        kitchen.pinned = task.id
        let coming = TaskEntry.upcoming(kitchen, from: now)
        XCTAssertEqual(coming.prefix(2).map(\.title), ["b", "a"])
        XCTAssertEqual(coming[1].date, task.hiddenUntil)

        kitchen.start(task.id, now: now)
        XCTAssertEqual(TaskEntry(kitchen, at: now).startedAt, now)

        kitchen.takeOff(until: now.addingTimeInterval(1800), now: now)
        let resting = TaskEntry.upcoming(kitchen, from: now)
        XCTAssertTrue(resting[0].isResting)
        XCTAssertNil(resting[0].taskID, "No buttons during time off")
        XCTAssertEqual(resting[1].date, kitchen.offUntil)
        XCTAssertFalse(resting[1].isResting)
    }

    /// Pictures of the widget in every look, to check by eye.
    @MainActor
    func testWidgetPictures() throws {
        let items = [Ingredient.carrot, .herb, .tomato, .potato].map { Finished(title: "", ingredient: $0, at: now) }
        func entry(_ look: Look, _ title: String = "Call the dentist", running: Bool = false, resting: Bool = false) -> TaskEntry {
            TaskEntry(date: now, title: title, detail: resting ? "Back tomorrow" : "Due tomorrow at 3:00 PM",
                      taskID: resting ? nil : UUID(), startedAt: running ? Date.now.addingTimeInterval(-754) : nil,
                      pot: Soup(day: today, items: items), look: look, isResting: resting)
        }
        func tile(_ entry: TaskEntry, wide: Bool) -> some View {
            TaskCard(entry: entry, isWide: wide)
                .padding(16)
                .frame(width: wide ? 329 : 155, height: 155)
                .background(entry.look.color(.page), in: RoundedRectangle(cornerRadius: 22))
        }
        func picture(_ name: String, _ entries: [TaskEntry], wide: Bool) throws {
            let columns = wide ? 2 : 4
            let rows = stride(from: 0, to: entries.count, by: columns).map { Array(entries[$0..<min($0 + columns, entries.count)]) }
            let renderer = ImageRenderer(content: VStack(alignment: .leading, spacing: 10) {
                ForEach(rows.indices, id: \.self) { row in
                    HStack(spacing: 10) { ForEach(rows[row].indices, id: \.self) { tile(rows[row][$0], wide: wide) } }
                }
            }
            .padding(10)
            .background(Color.gray))
            renderer.scale = 2
            let attachment = XCTAttachment(image: try XCTUnwrap(renderer.uiImage))
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let long = "Ask the insurance company about the claim for the roof and the fence"
        let entries = Look.allCases.enumerated().map { entry($1, running: $0 % 2 == 1) } + [entry(.soup, long)]
        try picture("widgets-small", entries + [entry(.soup, resting: true), entry(.night, long), entry(.plain, running: true)], wide: false)
        try picture("widgets-wide", entries, wide: true)

        let lock = ImageRenderer(content: LockCard(entry: entry(.soup, long)).frame(width: 160, height: 72).padding(10).background(.white))
        lock.scale = 2
        let attachment = XCTAttachment(image: try XCTUnwrap(lock.uiImage))
        attachment.name = "widgets-lock"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
