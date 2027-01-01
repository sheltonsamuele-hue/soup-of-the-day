import EventKit
import XCTest
@testable import SoupOfTheDay

final class SoupTests: XCTestCase {
    func testGroupNameFollowsXtoolRenaming() {
        XCTAssertEqual(AppGroup.identifier(forBundleID: "com.soupoftheday.k7m4q2"), "group.com.soupoftheday.k7m4q2")
        XCTAssertEqual(
            AppGroup.identifier(forBundleID: "XTL-AB12CD34EF.com.soupoftheday.k7m4q2"),
            "group.XTL-AB12CD34EF.com.soupoftheday.k7m4q2"
        )
        XCTAssertEqual(
            AppGroup.identifier(forBundleID: "XTL-AB12CD34EF.com.soupoftheday.k7m4q2.widget"),
            "group.XTL-AB12CD34EF.com.soupoftheday.k7m4q2"
        )
    }

    func testAppCanReachSharedStorage() {
        XCTAssertNotNil(AppGroup.containerURL)
    }

    func testSavedTaskSurvivesReload() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        XCTAssertNil(try TaskStore(directory: directory, isShared: false).load())
        let task = SavedTask(title: "Chop carrots", savedAt: Date(timeIntervalSince1970: 1_800_000_000))
        try TaskStore(directory: directory, isShared: false).save(task)
        XCTAssertEqual(try TaskStore(directory: directory, isShared: false).load(), task)
    }

    func testPriorityMapsBothWays() {
        XCTAssertEqual([0, 1, 4, 5, 6, 9].map { Importance(priority: $0) }, [.none, .high, .high, .medium, .low, .low])
        for importance in Importance.allCases {
            XCTAssertEqual(Importance(priority: importance.rawValue), importance)
        }
    }

    func testEditChangesOnlyWhatWasTouched() {
        let reminder = makeReminder(hour: 9)
        TaskEdit(title: "New title").apply(to: reminder)
        XCTAssertEqual(reminder.title, "New title")
        XCTAssertEqual(reminder.priority, 3)
        XCTAssertEqual(reminder.notes, "Keep me")
        XCTAssertEqual(reminder.dueDateComponents?.hour, 9)
        XCTAssertEqual(reminder.alarms?.count, 1)
    }

    func testMovingTheDueDateMovesItsAlert() throws {
        let reminder = makeReminder(hour: 9)
        let old = try XCTUnwrap(reminder.dueDateComponents.flatMap(DueDate.date(from:)))
        let new = old.addingTimeInterval(26 * 3600)
        TaskEdit(due: .set(new, hasTime: true)).apply(to: reminder)
        XCTAssertEqual(reminder.dueDateComponents.flatMap(DueDate.date(from:)), new)
        XCTAssertEqual(reminder.alarms?.compactMap(\.absoluteDate), [new])
    }

    func testAllDayDueDateStaysAllDay() {
        let reminder = makeReminder(hour: nil)
        TaskEdit(due: .set(Date(timeIntervalSince1970: 1_800_000_000), hasTime: false)).apply(to: reminder)
        XCTAssertNotNil(reminder.dueDateComponents?.day)
        XCTAssertNil(reminder.dueDateComponents?.hour)
    }

    func testClearingTheDueDateClearsItsAlert() {
        let reminder = makeReminder(hour: 9)
        TaskEdit(due: .clear).apply(to: reminder)
        XCTAssertNil(reminder.dueDateComponents)
        XCTAssertTrue(reminder.alarms?.isEmpty ?? true)
    }

    private func makeReminder(hour: Int?) -> EKReminder {
        let reminder = EKReminder(eventStore: EKEventStore())
        reminder.title = "Old title"
        reminder.notes = "Keep me"
        reminder.priority = 3
        let components = DateComponents(
            calendar: Calendar(identifier: .gregorian), year: 2027, month: 3, day: 10, hour: hour, minute: hour.map { _ in 0 }
        )
        reminder.dueDateComponents = components
        if hour != nil, let date = DueDate.date(from: components) { reminder.addAlarm(EKAlarm(absoluteDate: date)) }
        return reminder
    }

    func testReadsRenewalDateFromProfile() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["ExpirationDate": date], format: .xml, options: 0
        )
        let profile = Data([0x30, 0x82, 0xFF]) + plist + Data([0x00, 0xA0])
        XCTAssertEqual(InstallInfo.expirationDate(fromProfile: profile), date)
        XCTAssertNil(InstallInfo.expirationDate(fromProfile: Data([1, 2, 3])))
    }
}
