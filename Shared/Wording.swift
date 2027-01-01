import Foundation

/// The short phrases the app and widget share.
enum Wording {
    static func duration(_ minutes: Int) -> String {
        // The joined space keeps a number on the same line as its unit.
        let space = "\u{00A0}"
        guard minutes >= 60 else { return "\(minutes)\(space)min" }
        let hours = "\(minutes / 60)\(space)h", rest = minutes % 60
        return rest == 0 ? hours : "\(hours) \(rest)\(space)min"
    }

    static func due(_ task: SoupTask, now: Date) -> String? {
        guard let due = task.due else { return nil }
        let days = due.days(after: Day(now))
        let date = due.start()
        let weekday = date.formatted(.dateTime.weekday(.wide))
        let short = date.formatted(.dateTime.month(.abbreviated).day())
        var text = switch days {
        case ..<(-6): "Was due \(short)"
        case -6 ... -2: "Was due \(weekday)"
        case -1: "Was due yesterday"
        case 0: "Due today"
        case 1: "Due tomorrow"
        case 2...6: "Due \(weekday)"
        default: "Due \(short)"
        }
        if let minute = task.dueMinute {
            text += " at \(due.date(atMinute: minute).formatted(date: .omitted, time: .shortened))"
        }
        return text
    }

    /// Why this task is the one showing.
    static func reason(_ task: SoupTask, in kitchen: Kitchen, now: Date) -> String {
        let first = due(task, now: now) ?? (task.weight == .must ? "Marked as a must" : "No due date")
        let estimate = duration(kitchen.estimate(task))
        let second = kitchen.hasLearned(task) ? "Usually takes you \(estimate)"
            : task.guess == nil ? "No time guess yet" : "You guessed \(estimate)"
        return "\(first). \(second)."
    }

    static func overload(_ overload: Overload, now: Date) -> String {
        var marker = overload.task
        marker.due = overload.due
        marker.dueMinute = nil
        let due = (Self.due(marker, now: now) ?? "Due today").replacingOccurrences(of: "Was due", with: "due").startingLowercase
        return "\(overload.kind.name) tasks \(due) are \(duration(overload.over)) over your free time. Want to ask for help?"
    }

    static func back(_ date: Date, now: Date) -> String {
        let days = Day(date).days(after: Day(now))
        if days == 0 { return "at \(date.formatted(date: .omitted, time: .shortened))" }
        if days == 1 { return "tomorrow" }
        if days < 7 { return "on \(date.formatted(.dateTime.weekday(.wide)))" }
        return "on \(date.formatted(.dateTime.month(.abbreviated).day()))"
    }
}

private extension String {
    var startingLowercase: String { prefix(1).lowercased() + dropFirst() }
}
