import Foundation

/// A stretch of the day, in minutes after midnight.
struct Hours: Codable, Equatable {
    var start: Int
    var end: Int
    var isValid: Bool { start < end }
}

/// Time that isn't free, set by hand.
struct BlockOut: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var day: Day
    var hours: Hours
    /// Repeats on the same weekday every week from `day`.
    var isWeekly = false

    func covers(_ other: Day) -> Bool {
        let days = other.days(after: day)
        return days == 0 || (isWeekly && days > 0 && days % 7 == 0)
    }
}

/// Someone to ask when there's too much. Messages are only drafted.
struct Helper: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var kind: Kind
}

struct Plan: Codable, Equatable {
    static let mostReminders = 12

    var work = Hours(start: 540, end: 1020)
    var personal = Hours(start: 1050, end: 1260)
    /// 1 is Sunday, as in Calendar.
    var workDays: Set<Int> = [2, 3, 4, 5, 6]
    var blocks: [BlockOut] = []
    var helpers: [Helper] = []
    var reminders = [540]
    /// Nil turns the evening notice off. The review itself is always in My day.
    var reviewAt: Int? = 1230
    var nudgesInGaps = true
    var warnsOfOverload = true
    var calendarsOff: Set<String> = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Plan()
        work = try c.decodeIfPresent(Hours.self, forKey: .work) ?? standard.work
        personal = try c.decodeIfPresent(Hours.self, forKey: .personal) ?? standard.personal
        workDays = try c.decodeIfPresent(Set<Int>.self, forKey: .workDays) ?? standard.workDays
        blocks = try c.decodeIfPresent([BlockOut].self, forKey: .blocks) ?? []
        helpers = try c.decodeIfPresent([Helper].self, forKey: .helpers) ?? []
        reminders = try c.decodeIfPresent([Int].self, forKey: .reminders) ?? standard.reminders
        // Missing means turned off, because nil isn't written.
        reviewAt = try c.decodeIfPresent(Int.self, forKey: .reviewAt)
        nudgesInGaps = try c.decodeIfPresent(Bool.self, forKey: .nudgesInGaps) ?? true
        warnsOfOverload = try c.decodeIfPresent(Bool.self, forKey: .warnsOfOverload) ?? true
        calendarsOff = try c.decodeIfPresent(Set<String>.self, forKey: .calendarsOff) ?? []
    }

    func hours(for kind: Kind) -> Hours { kind == .work ? work : personal }
    func helper(for kind: Kind) -> Helper? { helpers.first { $0.kind == kind } ?? helpers.first }
}

struct Overload: Equatable {
    let kind: Kind
    let due: Day
    /// Minutes of work beyond the free time there is.
    let over: Int
    /// Handing this one off would help most.
    let task: SoupTask
}

struct Slot: Identifiable, Equatable {
    let id: String
    let time: DateInterval
    let title: String
    let isBusy: Bool
}

struct DayOutlook: Equatable {
    var slots: [Slot] = []
    /// Due by today, with no room left.
    var late: [SoupTask] = []
}

extension Kitchen {
    func isOff(at now: Date) -> Bool { offUntil.map { $0 > now } ?? false }

    private func blocked(_ day: Day, _ busy: [DateInterval]) -> [DateInterval] {
        let start = day.start(), end = day.adding(1).start()
        let mine = plan.blocks.filter { $0.covers(day) && $0.hours.isValid }.map {
            DateInterval(start: day.date(atMinute: $0.hours.start), end: day.date(atMinute: $0.hours.end))
        }
        let all = mine + busy.filter { $0.start < end && $0.end > start && $0.duration > 0 }
        return all.sorted { $0.start < $1.start }
    }

    /// The free stretches for one kind of task, from now on.
    func openings(_ kind: Kind, on day: Day, now: Date, busy: [DateInterval]) -> [DateInterval] {
        let hours = plan.hours(for: kind)
        guard hours.isValid else { return [] }
        if kind == .work, !plan.workDays.contains(Calendar.soup.component(.weekday, from: day.start())) { return [] }
        var cursor = max(day.date(atMinute: hours.start), now, offUntil ?? now)
        let end = day.date(atMinute: hours.end)
        var found: [DateInterval] = []
        for taken in blocked(day, busy) where cursor < end {
            if taken.start > cursor { found.append(DateInterval(start: cursor, end: min(taken.start, end))) }
            cursor = max(cursor, taken.end)
        }
        if cursor < end { found.append(DateInterval(start: cursor, end: end)) }
        return found
    }

    /// Free minutes, less 15% because days never go exactly to plan.
    func freeMinutes(_ kind: Kind, on day: Day, now: Date, busy: [DateInterval]) -> Int {
        let total = openings(kind, on: day, now: now, busy: busy).reduce(0) { $0 + $1.duration }
        return Int(total / 60 * 0.85)
    }

    /// Free minutes of either kind, counting overlapping hours once.
    func freeMinutes(on day: Day, now: Date, busy: [DateInterval]) -> Int {
        let work = openings(.work, on: day, now: now, busy: busy)
        let rest = openings(.personal, on: day, now: now, busy: busy).flatMap { gap in
            work.reduce([gap]) { left, taken in left.flatMap { $0.subtracting(taken) } }
        }
        return Int((work + rest).reduce(0) { $0 + $1.duration } / 60 * 0.85)
    }

    /// What's left of a task after the time already put in.
    func remaining(_ task: SoupTask, now: Date) -> Int {
        var spent = task.spent
        if let run, run.taskID == task.id { spent += max(0, now.timeIntervalSince(run.startedAt)) }
        return max(1, estimate(task) - Int(spent / 60))
    }

    /// The first deadline in the next two weeks with more to do than time to do it.
    func overload(now: Date, busy: [DateInterval]) -> Overload? {
        let today = Day(now)
        for kind in [Kind.work, .personal] {
            let due = tasks.filter { $0.kind == kind && !$0.isLetGo && $0.due != nil }
                .sorted { ($0.due ?? today) < ($1.due ?? today) }
            var needed = 0, free = 0, counted = -1
            var biggest: SoupTask?
            for (index, task) in due.enumerated() {
                guard let day = task.due else { continue }
                let left = remaining(task, now: now)
                needed += left
                if biggest.map({ left > remaining($0, now: now) }) ?? true { biggest = task }
                // Look at a deadline once, after everything due that day is added.
                if index + 1 < due.count, due[index + 1].due == day { continue }
                let days = max(0, day.days(after: today))
                if days > 14 { break }
                while counted < days {
                    counted += 1
                    free += freeMinutes(kind, on: today.adding(counted), now: now, busy: busy)
                }
                if needed > free, let biggest {
                    return Overload(kind: kind, due: day, over: needed - free, task: biggest)
                }
            }
        }
        return nil
    }

    /// Lays today's tasks into the free stretches, best first.
    func outlook(now: Date, busy: [DateInterval]) -> DayOutlook {
        let today = Day(now)
        var outlook = DayOutlook()
        for (index, taken) in blocked(today, busy).enumerated() where taken.end > now {
            let name = plan.blocks.first {
                $0.covers(today) && !$0.name.isEmpty && today.date(atMinute: $0.hours.start) == taken.start
            }?.name
            outlook.slots.append(Slot(id: "busy-\(index)", time: taken, title: name ?? "Busy", isBusy: true))
        }
        var open = [Kind.work, .personal].reduce(into: [Kind: [DateInterval]]()) {
            $0[$1] = openings($1, on: today, now: now, busy: busy)
        }
        for task in ranked(now: now) {
            let length = TimeInterval(remaining(task, now: now) * 60)
            guard let index = open[task.kind]?.firstIndex(where: { $0.duration >= length }),
                  let gap = open[task.kind]?[index] else {
                if let due = task.due, due <= today { outlook.late.append(task) }
                continue
            }
            let time = DateInterval(start: gap.start, duration: length)
            outlook.slots.append(Slot(id: task.id.uuidString, time: time, title: task.title, isBusy: false))
            // Work and personal hours may overlap, so the time is used up for both.
            for kind in Kind.allCases {
                open[kind] = open[kind]?.flatMap { $0.subtracting(time) }
            }
        }
        outlook.slots.sort { $0.time.start < $1.time.start }
        return outlook
    }
}

extension DateInterval {
    func subtracting(_ other: DateInterval) -> [DateInterval] {
        guard start < other.end, other.start < end else { return [self] }
        var rest: [DateInterval] = []
        if start < other.start { rest.append(DateInterval(start: start, end: other.start)) }
        if other.end < end { rest.append(DateInterval(start: other.end, end: end)) }
        return rest
    }
}
