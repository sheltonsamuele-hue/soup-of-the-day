import Foundation

extension Calendar {
    /// Due dates use the Gregorian calendar whatever the phone is set to, as Reminders does.
    static var soup: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = .current
        return calendar
    }
}

/// A calendar day with no time zone, so a due date never shifts when you travel.
struct Day: Hashable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date, calendar: Calendar = .soup) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 2000, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    private var utcDate: Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    func adding(_ count: Int, _ unit: Calendar.Component = .day) -> Day {
        guard let date = Self.utc.date(byAdding: unit, value: count, to: utcDate) else { return self }
        return Day(date, calendar: Self.utc)
    }

    /// How many days this is after the other one. Negative when it is earlier.
    func days(after other: Day) -> Int {
        Int((utcDate.timeIntervalSince(other.utcDate) / 86400).rounded())
    }

    /// Midnight, or the first moment of the day where clocks skip midnight.
    func start(calendar: Calendar = .soup) -> Date {
        // Noon always exists, so finding the day from there is safe.
        let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? utcDate
        return calendar.startOfDay(for: noon)
    }

    func date(atMinute minute: Int, calendar: Calendar = .soup) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: minute / 60, minute: minute % 60
        )) ?? start(calendar: calendar)
    }

    /// Such as 2027-01-31.
    var text: String { String(format: "%04d-%02d-%02d", year, month, day) }

    static func < (a: Day, b: Day) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }
}

extension Day: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let parts = try container.decode(String.self).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a date")
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
