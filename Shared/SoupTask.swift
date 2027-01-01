import Foundation

enum Weight: Int, Codable, CaseIterable, Identifiable {
    case nice = 10, should = 25, must = 40

    var id: Int { rawValue }
    var name: String {
        switch self {
        case .nice: "Nice to do"
        case .should: "Should do"
        case .must: "Must do"
        }
    }
}

enum Kind: String, Codable, CaseIterable, Identifiable {
    case personal, work

    var id: String { rawValue }
    var name: String { self == .work ? "Work" : "Personal" }
}

enum Repeats: String, Codable, CaseIterable, Identifiable {
    case never, daily, weekly, monthly

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    /// The next date after both today and the current one. Counting from the
    /// first date keeps a task on the 31st from sliding to the 28th for good.
    func next(after due: Day, today: Day, anchor: Day) -> Day? {
        let floor = max(due, today)
        switch self {
        case .never:
            return nil
        case .daily:
            return floor.adding(1)
        case .weekly:
            let weeks = max(0, floor.days(after: anchor)) / 7
            return anchor.adding((weeks + 1) * 7)
        case .monthly:
            var months = max(0, (floor.year - anchor.year) * 12 + floor.month - anchor.month)
            while anchor.adding(months, .month) <= floor { months += 1 }
            return anchor.adding(months, .month)
        }
    }
}

/// Ties a task to the one it mirrors in Apple's Reminders app.
struct ReminderLink: Codable, Equatable {
    var id: String
    var listID: String
    var listName: String
    var repeats = false
    var canEdit = true
}

struct SoupTask: Codable, Equatable, Identifiable {
    var id = UUID()
    var title: String
    var weight = Weight.should
    var due: Day?
    /// Minutes after midnight, for reminders that have a time.
    var dueMinute: Int?
    /// Nil until someone guesses.
    var guess: Int?
    var kind = Kind.personal
    var repeats = Repeats.never
    /// The first date of a repeating task.
    var anchor: Day?
    var made: Date
    var skips = 0
    var hiddenUntil: Date?
    /// Seconds already worked, from before it was last stopped.
    var spent: TimeInterval = 0
    var reminder: ReminderLink?
    /// A reminder that was let go here. It stays in Reminders.
    var isLetGo = false

    var key: String { Self.key(title) }

    static func key(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    func isHidden(at now: Date) -> Bool { hiddenUntil.map { $0 > now } ?? false }
}

extension SoupTask {
    // Anything a newer version adds is optional here, so older files keep opening.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        made = try c.decode(Date.self, forKey: .made)
        weight = try c.decodeIfPresent(Weight.self, forKey: .weight) ?? .should
        due = try c.decodeIfPresent(Day.self, forKey: .due)
        dueMinute = try c.decodeIfPresent(Int.self, forKey: .dueMinute)
        guess = try c.decodeIfPresent(Int.self, forKey: .guess)
        kind = try c.decodeIfPresent(Kind.self, forKey: .kind) ?? .personal
        repeats = try c.decodeIfPresent(Repeats.self, forKey: .repeats) ?? .never
        anchor = try c.decodeIfPresent(Day.self, forKey: .anchor)
        skips = try c.decodeIfPresent(Int.self, forKey: .skips) ?? 0
        hiddenUntil = try c.decodeIfPresent(Date.self, forKey: .hiddenUntil)
        spent = try c.decodeIfPresent(TimeInterval.self, forKey: .spent) ?? 0
        reminder = try c.decodeIfPresent(ReminderLink.self, forKey: .reminder)
        isLetGo = try c.decodeIfPresent(Bool.self, forKey: .isLetGo) ?? false
    }
}

enum Ingredient: String, Codable, CaseIterable {
    case carrot, onion, potato, herb, mushroom, tomato

    var name: String { rawValue.capitalized }
}

struct Finished: Codable, Equatable, Identifiable {
    var id = UUID()
    var title: String
    var ingredient: Ingredient
    /// Nil when it wasn't timed.
    var minutes: Int?
    var at: Date
}

/// One day's finished tasks.
struct Soup: Codable, Equatable, Identifiable {
    var id = UUID()
    var day: Day
    var items: [Finished] = []

    var name: String {
        var counts: [Ingredient: Int] = [:]
        for item in items { counts[item.ingredient, default: 0] += 1 }
        let order = counts.keys.sorted {
            counts[$0] == counts[$1] ? $0.rawValue < $1.rawValue : counts[$0, default: 0] > counts[$1, default: 0]
        }
        guard let first = order.first else { return "Soup" }
        if order.count > 3 { return "Farmhouse \(first.rawValue) soup" }
        if order.count > 1 { return "\(first.name) and \(order[1].rawValue) soup" }
        return "\(first.name) soup"
    }
}
