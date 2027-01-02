import Foundation

enum ListUse: String, Codable, CaseIterable, Identifiable {
    case personal, work, off

    var id: String { rawValue }
    var name: String {
        switch self {
        case .personal: "Personal"
        case .work: "Work"
        case .off: "Don’t use"
        }
    }
}

struct Run: Codable, Equatable {
    var taskID: UUID
    var startedAt: Date
}

/// Everything the app remembers, and the rules for what comes next.
struct Kitchen: Codable, Equatable {
    static let currentVersion = 1

    var version = Kitchen.currentVersion
    var tasks: [SoupTask] = []
    /// What is known about reminders that aren't on the list right now, by reminder ID.
    var parked: [String: SoupTask] = [:]
    /// Real minutes for past tasks, by title.
    var history: [String: [Int]] = [:]
    var pot: Soup
    var book: [Soup] = []
    var run: Run?
    var pinned: UUID?
    var listUses: [String: ListUse] = [:]
    /// The Reminders list new tasks go to. Nil keeps them in this app.
    var saveTo: String?
    var plan = Plan()
    /// Set during time off. Nothing nudges until then.
    var offUntil: Date?
    var look = Look.soup

    init(now: Date = .now) { pot = Soup(day: Day(now)) }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        guard version <= Self.currentVersion else { throw StoreProblem.newerVersion }
        tasks = try c.decode([SoupTask].self, forKey: .tasks)
        pot = try c.decode(Soup.self, forKey: .pot)
        book = try c.decode([Soup].self, forKey: .book)
        parked = try c.decodeIfPresent([String: SoupTask].self, forKey: .parked) ?? [:]
        history = try c.decodeIfPresent([String: [Int]].self, forKey: .history) ?? [:]
        run = try c.decodeIfPresent(Run.self, forKey: .run)
        pinned = try c.decodeIfPresent(UUID.self, forKey: .pinned)
        listUses = try c.decodeIfPresent([String: ListUse].self, forKey: .listUses) ?? [:]
        saveTo = try c.decodeIfPresent(String.self, forKey: .saveTo)
        plan = try c.decodeIfPresent(Plan.self, forKey: .plan) ?? Plan()
        offUntil = try c.decodeIfPresent(Date.self, forKey: .offUntil)
        // A look this version doesn't have shouldn't keep the tasks from opening.
        look = (try? c.decodeIfPresent(Look.self, forKey: .look)) ?? .soup
    }

    func task(_ id: UUID?) -> SoupTask? { tasks.first { $0.id == id } }

    private mutating func update(_ id: UUID, _ change: (inout SoupTask) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        change(&tasks[index])
    }

    // MARK: Estimates

    /// The guess counts once, next to each real time.
    func estimate(_ task: SoupTask) -> Int {
        let times = history[task.key] ?? []
        guard !times.isEmpty else { return task.guess ?? 15 }
        let all = times + [task.guess].compactMap { $0 }
        return max(1, Int((Double(all.reduce(0, +)) / Double(all.count)).rounded()))
    }

    func hasLearned(_ task: SoupTask) -> Bool { !(history[task.key] ?? []).isEmpty }

    private mutating func learn(_ key: String, _ minutes: Int) {
        history[key] = Array(((history[key] ?? []) + [minutes]).suffix(8))
    }

    // MARK: Ranking

    func score(_ task: SoupTask, now: Date) -> Int {
        guard let due = task.due else {
            return task.weight.rawValue + min(15, max(0, Int(now.timeIntervalSince(task.made) / 86400)))
        }
        var days = due.days(after: Day(now))
        // Long tasks need an earlier start.
        if estimate(task) > 60 {
            switch days {
            case 8...: break
            case 4...7: days = 3
            case 2...3: days = 1
            default: days = min(days, 0)
            }
        }
        let urgency = switch days {
        case ...0: 60
        case 1: 45
        case 2...3: 25
        case 4...7: 10
        default: 0
        }
        return task.weight.rawValue + urgency
    }

    /// Every task that can be done now, best first.
    func ranked(now: Date, quick: Bool = false) -> [SoupTask] {
        let running = run?.taskID
        let ready = tasks.filter { task in
            if task.isLetGo { return false }
            if task.id == running { return true }
            if task.isHidden(at: now) { return false }
            return !quick || estimate(task) <= 15
        }
        let ranks = Dictionary(ready.map { ($0.id, rank($0, now: now)) }, uniquingKeysWith: { first, _ in first })
        return ready.sorted { a, b in
            guard let x = ranks[a.id], let y = ranks[b.id], x != y else { return a.made < b.made }
            return x.lexicographicallyPrecedes(y)
        }
    }

    /// Smaller comes first, compared number by number.
    private func rank(_ task: SoupTask, now: Date) -> [Int] {
        var lead = 2
        if task.id == run?.taskID { lead = 0 } else if task.id == pinned { lead = 1 }
        let days: Int = task.due?.days(after: Day(now)) ?? Int.max
        return [lead, -score(task, now: now), days, task.dueMinute ?? 1440, estimate(task)]
    }

    /// When the top task could change without anyone touching the app.
    func nextChange(after now: Date) -> Date {
        let midnight = Day(now).adding(1).start()
        return (tasks.compactMap(\.hiddenUntil) + [offUntil].compactMap { $0 }).filter { $0 > now }.reduce(midnight, min)
    }

    // MARK: Changes

    /// Puts yesterday's soup in the book when a new day starts.
    mutating func rollOver(now: Date) {
        guard pot.day != Day(now) else { return }
        serve(now: now)
    }

    mutating func takeOff(until date: Date, now: Date) {
        stop(now: now)
        offUntil = date
    }

    mutating func serve(now: Date) {
        if !pot.items.isEmpty { book.insert(pot, at: 0) }
        pot = Soup(day: Day(now))
    }

    mutating func start(_ id: UUID, now: Date) {
        stop(now: now)
        update(id) { $0.hiddenUntil = nil }
        run = Run(taskID: id, startedAt: now)
    }

    mutating func stop(now: Date) {
        guard let run else { return }
        update(run.taskID) { $0.spent += max(0, now.timeIntervalSince(run.startedAt)) }
        self.run = nil
    }

    struct Outcome: Equatable {
        var item: Finished
        /// Set when the timer was probably left running, so the time wasn't saved.
        var doubtful: Int?
    }

    mutating func finish(_ id: UUID, now: Date) -> Outcome? {
        rollOver(now: now)
        if run?.taskID == id { stop(now: now) }
        guard let task = task(id) else { return nil }
        let expected = estimate(task)
        var item = Finished(title: task.title, ingredient: ingredient(for: task), minutes: nil, at: now)
        var doubtful: Int?
        if task.spent > 0 {
            let minutes = max(1, Int((task.spent / 60).rounded()))
            if minutes > max(expected * 4, expected + 120) {
                doubtful = minutes
            } else {
                item.minutes = minutes
                learn(task.key, minutes)
            }
        }
        pot.items.append(item)
        remove(id)

        var again = task
        again.spent = 0
        again.skips = 0
        again.hiddenUntil = nil
        if let link = task.reminder {
            // Reminders decides the next date. This keeps the guess for when it returns.
            parked[link.id] = again
        } else if task.repeats != .never {
            let today = Day(now)
            let due = task.due ?? today
            let next = task.repeats.next(after: due, today: today, anchor: task.anchor ?? due) ?? today
            again.id = UUID()
            again.made = now
            again.due = next
            again.anchor = task.anchor ?? due
            again.hiddenUntil = next.start()
            tasks.append(again)
        }
        return Outcome(item: item, doubtful: doubtful)
    }

    func ingredient(for task: SoupTask) -> Ingredient {
        if task.repeats != .never || task.reminder?.repeats == true { return .tomato }
        if task.weight == .must { return .mushroom }
        let isShort = estimate(task) <= 15
        return task.kind == .work ? (isShort ? .onion : .potato) : (isShort ? .herb : .carrot)
    }

    mutating func fixTime(of itemID: UUID, to minutes: Int) {
        func fix(_ soup: inout Soup) -> Finished? {
            guard let index = soup.items.firstIndex(where: { $0.id == itemID }) else { return nil }
            let old = soup.items[index]
            soup.items[index].minutes = minutes
            return old
        }
        var found = fix(&pot)
        for index in book.indices where found == nil { found = fix(&book[index]) }
        guard let found else { return }
        let key = SoupTask.key(found.title)
        if let old = found.minutes, let index = history[key]?.lastIndex(of: old) {
            history[key]?[index] = minutes
        } else {
            learn(key, minutes)
        }
    }

    mutating func hide(_ id: UUID, until date: Date, countsAsSkip: Bool = true, now: Date) {
        if run?.taskID == id { stop(now: now) }
        if pinned == id { pinned = nil }
        update(id) {
            $0.hiddenUntil = date
            if countsAsSkip { $0.skips += 1 }
        }
    }

    mutating func resetSkips(_ id: UUID) { update(id) { $0.skips = 0 } }

    mutating func pin(_ id: UUID, now: Date) {
        if run?.taskID != id { stop(now: now) }
        pinned = id
        update(id) {
            $0.hiddenUntil = nil
            $0.isLetGo = false
        }
    }

    /// Adds a tiny step that comes first. The full task stays on the list.
    mutating func shrink(_ id: UUID, to step: String, now: Date) {
        guard let task = task(id) else { return }
        stop(now: now)
        var small = SoupTask(title: step, made: now)
        small.guess = 5
        small.due = task.due
        small.weight = task.weight
        small.kind = task.kind
        tasks.append(small)
        update(id) { $0.skips = 0 }
        pinned = small.id
    }

    /// Reminders are only hidden here. Nothing is deleted from Apple's app.
    mutating func letGo(_ id: UUID, now: Date) {
        if run?.taskID == id { stop(now: now) }
        if pinned == id { pinned = nil }
        if task(id)?.reminder != nil {
            update(id) { $0.isLetGo = true }
        } else {
            remove(id)
        }
    }

    mutating func bringBack(_ id: UUID) {
        update(id) {
            $0.isLetGo = false
            $0.hiddenUntil = nil
            $0.skips = 0
        }
    }

    mutating func remove(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        if run?.taskID == id { run = nil }
        if pinned == id { pinned = nil }
    }

    /// Saves an edited copy of a task.
    mutating func replace(_ task: SoupTask) {
        guard let old = self.task(task.id) else { return }
        var task = task
        if old.key != task.key, history[task.key] == nil { history[task.key] = history[old.key] }
        if task.repeats != .never {
            task.due = task.due ?? Day(.now)
            if old.due != task.due || old.repeats != task.repeats || task.anchor == nil { task.anchor = task.due }
        } else {
            task.anchor = nil
        }
        // A new date is a fresh decision, so the task is no longer put off.
        if old.due != task.due { task.hiddenUntil = nil }
        update(task.id) { $0 = task }
    }

    mutating func add(_ task: SoupTask, now: Date) {
        var task = task
        if task.repeats != .never {
            task.due = task.due ?? Day(now)
            task.anchor = task.due
        }
        tasks.append(task)
    }
}
