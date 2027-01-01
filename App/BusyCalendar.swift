import EventKit

struct CalendarInfo: Identifiable, Equatable {
    let id: String
    let name: String
}

/// Reads when the person is busy. It never changes the calendar, and keeps only times, not event names.
@MainActor
final class BusyCalendar {
    enum Access { case unknown, granted, denied }

    private let store = EKEventStore()
    private(set) var access = Access.unknown

    init() { updateAccess() }

    func connect() async throws {
        if try await store.requestFullAccessToEvents() {
            store.reset()
            access = .granted
        } else {
            access = .denied
        }
    }

    func calendars() -> [CalendarInfo] {
        updateAccess()
        guard access == .granted else { return [] }
        return store.calendars(for: .event)
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            .map { CalendarInfo(id: $0.calendarIdentifier, name: $0.title) }
    }

    /// Busy times for the next 16 days.
    func busy(now: Date, without off: Set<String>) -> [DateInterval] {
        updateAccess()
        guard access == .granted else { return [] }
        // No calendars would mean all of them to EventKit, so stop here instead.
        let chosen = store.calendars(for: .event).filter { !off.contains($0.calendarIdentifier) }
        guard !chosen.isEmpty else { return [] }
        let today = Day(now)
        let events = store.events(matching: store.predicateForEvents(
            withStart: today.start(), end: today.adding(16).start(), calendars: chosen
        ))
        return events.filter(Self.takesTime).compactMap {
            guard let start = $0.startDate, let end = $0.endDate, end > start else { return nil }
            return DateInterval(start: start, end: end)
        }
    }

    private static func takesTime(_ event: EKEvent) -> Bool {
        if event.isAllDay || event.availability == .free || event.status == .canceled { return false }
        let me = event.attendees?.first { $0.isCurrentUser }
        return me?.participantStatus != .declined
    }

    private func updateAccess() {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: access = .granted
        // The system can lag just after the person taps Allow.
        case .notDetermined: if access != .granted { access = .unknown }
        default: access = .denied
        }
    }
}
