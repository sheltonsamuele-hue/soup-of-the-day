import EventKit
import Foundation

/// A task as it exists in Apple's Reminders app.
struct AppleTask: Identifiable, Equatable {
    let id: String
    let title: String
    let due: DateComponents?
    let importance: Importance
    let isRepeating: Bool
    let listID: String
    let listName: String
    let canEdit: Bool
    let created: Date?

    var hasTime: Bool { due?.hour != nil }
    var dueDate: Date? { due.flatMap(DueDate.date(from:)) }
}

/// Reminders stores priority as 0 to 9, where 1 is highest and 0 means none.
enum Importance: Int, CaseIterable, Identifiable {
    case none = 0, high = 1, medium = 5, low = 9

    var id: Int { rawValue }
    var name: String {
        switch self {
        case .none: "None"
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }

    init(priority: Int) {
        switch priority {
        case 1...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
}

enum DueDate {
    // EventKit only accepts Gregorian due dates.
    private static let gregorian = Calendar(identifier: .gregorian)

    static func date(from components: DateComponents) -> Date? {
        var calendar = gregorian
        if let zone = components.timeZone { calendar.timeZone = zone }
        return calendar.date(from: components)
    }

    static func components(from date: Date, hasTime: Bool, timeZone: TimeZone? = nil) -> DateComponents {
        var calendar = gregorian
        if let timeZone { calendar.timeZone = timeZone }
        let parts: Set<Calendar.Component> = hasTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
        var components = calendar.dateComponents(parts, from: date)
        components.calendar = calendar
        components.timeZone = timeZone
        return components
    }
}

/// Only the fields the person changed. Nil means leave it alone.
struct TaskEdit: Equatable {
    enum Due: Equatable {
        case clear
        case set(Date, hasTime: Bool)
    }

    var title: String?
    var importance: Importance?
    var due: Due?

    var isEmpty: Bool { self == TaskEdit() }

    func apply(to reminder: EKReminder) {
        if let title { reminder.title = title }
        if let importance { reminder.priority = importance.rawValue }
        switch due {
        case nil:
            break
        case .clear:
            reminder.dueDateComponents = nil
            reminder.startDateComponents = nil
            moveAlarms(of: reminder, by: nil)
        case .set(let date, let hasTime):
            let old = reminder.dueDateComponents
            let new = DueDate.components(from: date, hasTime: hasTime, timeZone: hasTime ? old?.timeZone : nil)
            reminder.dueDateComponents = new
            if reminder.startDateComponents != nil { reminder.startDateComponents = new }
            if let oldDate = old.flatMap(DueDate.date(from:)), let newDate = DueDate.date(from: new) {
                moveAlarms(of: reminder, by: newDate.timeIntervalSince(oldDate))
            }
        }
    }

    /// Alerts keep their own date, so they have to move with the due date.
    private func moveAlarms(of reminder: EKReminder, by interval: TimeInterval?) {
        for alarm in reminder.alarms ?? [] {
            guard let date = alarm.absoluteDate else { continue }
            reminder.removeAlarm(alarm)
            if let interval { reminder.addAlarm(EKAlarm(absoluteDate: date.addingTimeInterval(interval))) }
        }
    }
}

/// Reads and edits the person's own reminders. It never deletes anything.
@MainActor
final class AppleReminders: ObservableObject {
    enum Access { case unknown, granted, denied }

    enum Problem: LocalizedError {
        case missing, readOnly, noList

        var errorDescription: String? {
            switch self {
            case .missing: "That reminder no longer exists."
            case .readOnly: "That list can’t be edited."
            case .noList: "That Reminders list no longer exists. Choose another in Settings."
            }
        }
    }

    @Published private(set) var access = Access.unknown
    @Published private(set) var lists: [EKCalendar] = []

    private let store = EKEventStore()

    init() { updateAccess() }

    func connect() async throws {
        if try await store.requestFullAccessToReminders() {
            // The store was opened without access, so it has to start fresh.
            store.reset()
            access = .granted
        } else {
            access = .denied
        }
    }

    /// Every unfinished reminder. Nil means they couldn't be read, which is not the same as none.
    func fetch() async -> [AppleTask]? {
        updateAccess()
        guard access == .granted else {
            lists = []
            return []
        }
        lists = store.calendars(for: .reminder).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders?.map(AppleTask.init(reminder:)))
            }
        }
    }

    /// Returns the new reminder's ID.
    func add(to listID: String, _ edit: TaskEdit) throws -> String {
        guard let list = store.calendar(withIdentifier: listID) else { throw Problem.noList }
        guard list.allowsContentModifications else { throw Problem.readOnly }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        edit.apply(to: reminder)
        try save(reminder)
        return reminder.calendarItemIdentifier
    }

    func edit(_ id: String, _ edit: TaskEdit) throws {
        guard !edit.isEmpty else { return }
        let reminder = try find(id)
        edit.apply(to: reminder)
        try save(reminder)
    }

    func setCompleted(_ id: String, _ isCompleted: Bool) throws {
        let reminder = try find(id)
        reminder.isCompleted = isCompleted
        try save(reminder)
    }

    private func find(_ id: String) throws -> EKReminder {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw Problem.missing
        }
        // Pick up changes made elsewhere since the list was loaded.
        _ = reminder.refresh()
        guard reminder.calendar.allowsContentModifications else { throw Problem.readOnly }
        return reminder
    }

    private func save(_ reminder: EKReminder) throws {
        do {
            try store.save(reminder, commit: true)
        } catch {
            store.reset()
            throw error
        }
    }

    private func updateAccess() {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: access = .granted
        // The system can lag just after the person taps Allow.
        case .notDetermined: if access != .granted { access = .unknown }
        default: access = .denied
        }
    }
}

extension AppleTask {
    init(reminder: EKReminder) {
        id = reminder.calendarItemIdentifier
        title = reminder.title ?? ""
        due = reminder.dueDateComponents
        importance = Importance(priority: reminder.priority)
        isRepeating = reminder.hasRecurrenceRules
        listID = reminder.calendar?.calendarIdentifier ?? ""
        listName = reminder.calendar?.title ?? ""
        canEdit = reminder.calendar?.allowsContentModifications ?? false
        created = reminder.creationDate
    }
}
