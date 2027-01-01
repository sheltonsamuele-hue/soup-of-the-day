import Foundation

extension Weight {
    init(_ importance: Importance) {
        switch importance {
        case .high: self = .must
        case .low: self = .nice
        case .medium, .none: self = .should
        }
    }

    var importance: Importance {
        switch self {
        case .nice: .low
        case .should: .medium
        case .must: .high
        }
    }
}

extension TaskEdit {
    /// Only what differs, so nothing else in the reminder is touched.
    init(from old: SoupTask?, to new: SoupTask) {
        if old?.title != new.title { title = new.title }
        // A plain new task keeps Reminders' "no priority".
        if let old {
            if old.weight != new.weight { importance = new.weight.importance }
        } else if new.weight != .should {
            importance = new.weight.importance
        }
        if old?.due != new.due || old?.dueMinute != new.dueMinute {
            if let due = new.due {
                self.due = .set(new.dueMinute.map { due.date(atMinute: $0) } ?? due.start(), hasTime: new.dueMinute != nil)
            } else if old != nil {
                self.due = .clear
            }
        }
    }
}

extension Kitchen {
    func use(ofList id: String) -> ListUse { listUses[id] ?? .personal }

    /// Matches the list here to what Reminders has now. Guesses, skips and
    /// times belong to this app, so they are kept even if a reminder leaves and returns.
    mutating func sync(with found: [AppleTask], now: Date) {
        let wanted = found.filter { use(ofList: $0.listID) != .off }
        let wantedIDs = Set(wanted.map(\.id))
        for task in tasks {
            guard let link = task.reminder, !wantedIDs.contains(link.id) else { continue }
            if run?.taskID == task.id { stop(now: now) }
            parked[link.id] = self.task(task.id)
            remove(task.id)
        }
        for item in wanted {
            let index = tasks.firstIndex { $0.reminder?.id == item.id }
            let known = index.map { tasks[$0] } ?? parked.removeValue(forKey: item.id)
            var task = known ?? SoupTask(title: item.title, made: min(item.created ?? now, now))
            let oldDue = task.due
            let oldKey = task.key
            task.title = item.title
            task.weight = Weight(item.importance)
            task.due = item.dueDate.map { Day($0) }
            task.dueMinute = item.hasTime ? item.dueDate.map {
                let parts = Calendar.soup.dateComponents([.hour, .minute], from: $0)
                return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            } : nil
            task.kind = use(ofList: item.listID) == .work ? .work : .personal
            task.reminder = ReminderLink(
                id: item.id, listID: item.listID, listName: item.listName,
                repeats: item.isRepeating, canEdit: item.canEdit
            )
            // Like repeating tasks here, the next one waits for its day.
            if item.isRepeating, let due = task.due, known == nil || due != oldDue {
                task.hiddenUntil = due > Day(now) ? due.start() : nil
            }
            if oldKey != task.key, history[task.key] == nil { history[task.key] = history[oldKey] }
            if let index { tasks[index] = task } else { tasks.append(task) }
        }
    }
}
