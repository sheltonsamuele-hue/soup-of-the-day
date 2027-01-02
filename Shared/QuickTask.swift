import Foundation

/// Reads a spoken task, such as "call the dentist tomorrow at 3".
///
/// Only looks at the end of the sentence, and leaves anything it isn't sure of in the title.
enum QuickTask {
    private static let numbers = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
        "ten": 10, "fifteen": 15, "twenty": 20, "thirty": 30,
    ]
    private static let number = "\\d{1,3}|half an|an|a|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty"
    private static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let monthPattern = "jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?"
        + "|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?"
    private static let lead = "(?:(?:due|due on|due by|by|on)\\s+)?"
    private static let part = "(?:\\s+(?:morning|afternoon|evening|night))?"

    /// Words that need what follows them: "lunch for tomorrow", "the last Friday", "Black Friday".
    private static let needy: Set<String> = [
        "for", "from", "since", "until", "till", "of", "about", "to", "the", "last", "every", "each", "after", "before",
        "than", "and", "or", "a", "an", "in", "with", "is", "by", "on", "at", "this", "next", "between",
        "black", "good", "cyber", "taco", "super", "ash", "palm",
    ]

    static func read(_ text: String, now: Date) -> SoupTask {
        var title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = title.last, ".!?,".contains(last), title.count > 1, !title.lowercased().hasSuffix(".m.") {
            title.removeLast()
        }
        for opening in ["please remind me to ", "remind me to "] where title.lowercased().hasPrefix(opening) {
            title = String(title.dropFirst(opening.count))
        }
        let hint = title.lowercased(), today = Day(now)
        var day: Day?, minute: Int?, guess: Int?
        var isLooking = true
        while isLooking {
            isLooking = false
            if day == nil {
                day = cutDay(&title, today: today)
                if day != nil { isLooking = true }
            }
            if minute == nil {
                minute = cutTime(&title, hint: hint)
                if minute != nil { isLooking = true }
            }
            if guess == nil {
                guess = cutLength(&title)
                if guess != nil { isLooking = true }
            }
        }
        if let minute, day == nil {
            day = today.date(atMinute: minute) > now ? today : today.adding(1)
        }
        var task = SoupTask(title: title.prefix(1).uppercased() + title.dropFirst(), made: now)
        task.due = day
        task.dueMinute = minute
        task.guess = guess
        return task
    }

    // MARK: Pieces

    private static func cutDay(_ title: inout String, today: Day) -> Day? {
        let simple: Day? = cut(&title, lead + "(today|tonight|tomorrow)" + part) { words in
            words[0] == "tomorrow" ? today.adding(1) : today
        }
        if let simple { return simple }

        let weekday: Day? = cut(&title, lead + "(this |next )?(\(weekdays.joined(separator: "|")))" + part) { words in
            guard let wanted = weekdays.firstIndex(of: words[1]) else { return nil }
            // January 4, 1970, was a Sunday.
            let current = ((today.days(after: Day(year: 1970, month: 1, day: 4)) % 7) + 7) % 7
            if words[0] == "next " { return today.adding(7 - current + wanted) }
            let ahead = (wanted - current + 7) % 7
            return today.adding(ahead == 0 ? 7 : ahead)
        }
        if let weekday { return weekday }

        let wait: Day? = cut(&title, "(?:due\\s+)?in\\s+(\(number))\\s+(day|week|month)s?") { words in
            guard let amount = value(of: words[0]), amount > 0 else { return nil }
            if words[1] == "month" { return today.adding(amount, .month) }
            return today.adding(words[1] == "week" ? amount * 7 : amount)
        }
        if let wait { return wait }

        return cut(&title, lead + "(\(monthPattern))\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?") { words in
            guard let month = months.firstIndex(of: String(words[0].prefix(3))), let date = Int(words[1]) else { return nil }
            var day = Day(year: today.year, month: month + 1, day: date)
            if day < today { day = Day(year: today.year + 1, month: month + 1, day: date) }
            // February 30 would turn into a day in March.
            return day.adding(0) == day ? day : nil
        }
    }

    /// `hint` is the whole sentence: "at 9" is the morning, unless it says "tonight".
    private static func cutTime(_ title: inout String, hint: String) -> Int? {
        let exact: Int? = cut(&title, "(?:(?:at|by)\\s+)?(\\d{1,2})(?::(\\d{2}))?\\s*([ap])\\.?\\s?m\\.?") { words in
            guard let hour = Int(words[0]), (1...12).contains(hour) else { return nil }
            return minute(hour % 12 + (words[2] == "p" ? 12 : 0), words[1])
        }
        if let exact { return exact }

        let loose: Int? = cut(&title, "at\\s+(\\d{1,2})(?::(\\d{2}))?") { words in
            guard let hour = Int(words[0]), (1...23).contains(hour) else { return nil }
            if hour > 11 || hint.contains("morning") { return minute(hour, words[1]) }
            let isLate = ["night", "evening", "afternoon"].contains { hint.contains($0) }
            return minute(isLate || hour < 8 ? hour + 12 : hour, words[1])
        }
        if let loose { return loose }

        return cut(&title, "(?:at|by)\\s+(noon)") { _ in 720 }
    }

    private static func cutLength(_ title: inout String) -> Int? {
        let verb = "(?:it\\s+|which\\s+)?(?:takes|taking|should take|will take)\\s+(?:about\\s+)?"
        return cut(&title, verb + "(\(number))\\s+(min|hour|hr)(?:ute)?s?") { words in
            if words[0] == "half an" { return words[1] == "min" ? nil : 30 }
            guard let amount = value(of: words[0]), amount > 0 else { return nil }
            return min(words[1] == "min" ? amount : amount * 60, 480)
        }
    }

    private static func value(of word: String) -> Int? { Int(word) ?? numbers[word] }

    private static func minute(_ hour: Int, _ minutes: String) -> Int? {
        let extra = Int(minutes) ?? 0
        return extra < 60 ? hour * 60 + extra : nil
    }

    /// Takes the ending off when it makes sense. Something is always left for the title.
    private static func cut<Value>(_ title: inout String, _ pattern: String, _ read: ([String]) -> Value?) -> Value? {
        guard let regex = try? NSRegularExpression(pattern: "^(.+?),?\\s+(?:\(pattern))$", options: .caseInsensitive),
              let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
              let kept = Range(match.range(at: 1), in: title)
        else { return nil }
        let rest = String(title[kept])
        guard !needy.contains(rest.split(separator: " ").last?.lowercased() ?? "") else { return nil }
        let words = (2..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: title).map { title[$0].lowercased() } ?? ""
        }
        guard let value = read(words) else { return nil }
        title = rest
        return value
    }
}
