import Foundation

/// A notification to schedule. Worked out here so the rules can be tested.
struct Notice: Equatable {
    enum When: Equatable {
        /// Every day at this minute, even if the app isn't opened again.
        case daily(Int)
        case at(Date)
    }
    enum Style: String { case task, running, overload, review, plain }

    let id: String
    let when: When
    let title: String
    let body: String
    let style: Style
    var taskID: UUID?
}

extension Kitchen {
    /// iOS keeps 64 at most. This uses 12 reminders, a review, 8 nudges, 3 warnings and a renewal.
    /// During time off it uses up to 45 dated reminders instead.
    func notices(now: Date, busy: [DateInterval], expires: Date?) -> [Notice] {
        var found: [Notice] = []
        let today = Day(now)
        let times = Array(Set(plan.reminders)).sorted().prefix(Plan.mostReminders)

        func reminder(_ id: String, _ when: Notice.When, at date: Date) -> Notice {
            guard let task = ranked(now: date).first else {
                return Notice(id: id, when: when, title: look.isSoup ? "What’s cooking?" : "What’s next?", body: "Add a task whenever you’re ready.", style: .plain)
            }
            return Notice(id: id, when: when, title: "Next up", body: task.title, style: .task, taskID: task.id)
        }
        func review(_ id: String, _ when: Notice.When) -> Notice {
            Notice(id: id, when: when, title: look.isSoup ? "Time to put the lid on" : "That’s the day", body: "Take a minute to close out the day.", style: .review)
        }

        if let back = offUntil, back > now {
            // A daily notification can't wait for a start date, so these are dated.
            // Opening the app after the break puts the daily ones back.
            var all: [(minute: Int, isReview: Bool)] = times.map { ($0, false) }
            if let minute = plan.reviewAt { all.append((minute, true)) }
            all.sort { $0.minute < $1.minute }
            var day = Day(back)
            while found.count < 45, !all.isEmpty {
                for (minute, isReview) in all where found.count < 45 {
                    let date = day.date(atMinute: minute)
                    guard date > back else { continue }
                    let id = "after-\(found.count)"
                    found.append(isReview ? review(id, .at(date)) : reminder(id, .at(date), at: date))
                }
                day = day.adding(1)
            }
        } else {
            for minute in times {
                let first = today.date(atMinute: minute)
                let next = first > now ? first : today.adding(1).date(atMinute: minute)
                found.append(reminder("reminder-\(minute)", .daily(minute), at: next))
            }
            if let minute = plan.reviewAt { found.append(review("review", .daily(minute))) }
        }

        let quietUntil = max(now, offUntil ?? now)
        if plan.nudgesInGaps { found += gapNudges(now: now, after: quietUntil, busy: busy, reminders: Array(times)) }
        if plan.warnsOfOverload { found += warnings(now: now, after: quietUntil, busy: busy) }
        if let expires {
            let date = Day(expires).adding(-1).date(atMinute: 600)
            if date > quietUntil {
                found.append(Notice(
                    id: "renew", when: .at(date), title: "Renew Soup of the Day",
                    body: "It stops opening \(Wording.back(expires, now: date)). Press Run in Xcode on your Mac.", style: .plain
                ))
            }
        }
        return found
    }

    /// Up to two a day, and only right after something on the calendar or a block-out ends.
    private func gapNudges(now: Date, after quietUntil: Date, busy: [DateInterval], reminders: [Int]) -> [Notice] {
        var found: [Notice] = []
        for offset in 0..<4 {
            let day = Day(now).adding(offset)
            let blocks = plan.blocks.filter { $0.covers(day) }.map { day.date(atMinute: $0.hours.end) }
            let ends = Set(busy.map(\.end) + blocks)
            let gaps = Kind.allCases
                .flatMap { kind in openings(kind, on: day, now: now, busy: busy).map { (kind, $0) } }
                .filter { ends.contains($0.1.start) && $0.1.start > quietUntil && $0.1.duration >= 900 }
                .sorted { $0.1.start < $1.1.start }
            var today: [Date] = []
            for (kind, gap) in gaps where today.count < 2 {
                let isNearReminder = reminders.contains { abs(day.date(atMinute: $0).timeIntervalSince(gap.start)) < 1800 }
                let isTooSoon = today.contains { gap.start.timeIntervalSince($0) < 7200 }
                let minutes = Int(gap.duration / 60)
                guard !isNearReminder, !isTooSoon, let task = ranked(now: gap.start).first(where: {
                    $0.kind == kind && estimate($0) <= minutes
                }) else { continue }
                today.append(gap.start)
                found.append(Notice(
                    id: "gap-\(offset)-\(today.count)", when: .at(gap.start), title: "You have \(Wording.duration(minutes)) free",
                    body: "“\(task.title)” fits.", style: .task, taskID: task.id
                ))
            }
        }
        return found
    }

    private func warnings(now: Date, after quietUntil: Date, busy: [DateInterval]) -> [Notice] {
        func warning(_ id: String, _ date: Date, _ overload: Overload) -> Notice {
            Notice(id: id, when: .at(date), title: "More than fits", body: Wording.overload(overload, now: date),
                   style: .overload, taskID: overload.task.id)
        }
        var found: [Notice] = []
        let today = Day(now)
        for offset in 0..<3 where found.count < 2 {
            let date = today.adding(offset).date(atMinute: 510)
            if date > quietUntil, let overload = overload(now: date, busy: busy) {
                found.append(warning("warning-\(offset)", date, overload))
            }
        }
        // If today fits now, find when it would stop fitting if nothing got done.
        if overload(now: now, busy: busy) == nil {
            for minute in stride(from: 420, through: 1290, by: 30) {
                let date = today.date(atMinute: minute)
                guard date > quietUntil else { continue }
                if let overload = overload(now: date, busy: busy) {
                    found.append(warning("behind", date, overload))
                    break
                }
            }
        }
        return found
    }
}
