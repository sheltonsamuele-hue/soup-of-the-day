import SwiftUI
import WidgetKit

struct Toast: Equatable {
    var id = UUID()
    var text: String
    /// The finished item whose time can be corrected.
    var fix: Finished?
    var canUndo = false
}

enum Sheet: Identifiable, Equatable {
    case add, list, book, settings
    case later(SoupTask)
    case stuck(SoupTask)
    case fix(Finished, suggestion: Int, ranFor: Int?)

    var id: String {
        switch self {
        case .add: "add"
        case .list: "list"
        case .book: "book"
        case .settings: "settings"
        case .later(let task): "later-\(task.id)"
        case .stuck(let task): "stuck-\(task.id)"
        case .fix(let item, _, _): "fix-\(item.id)"
        }
    }
}

/// Runs the app: changes what's saved, keeps Reminders and the widget in step.
@MainActor
final class KitchenModel: ObservableObject {
    @Published private(set) var kitchen = Kitchen()
    /// Set when the saved file couldn't be read. Nothing is written until that is settled.
    @Published private(set) var loadProblem: String?
    @Published private(set) var now = Date.now
    @Published private(set) var access = AppleReminders.Access.unknown
    @Published private(set) var lists: [ReminderList] = []
    @Published private(set) var isHappy = false
    @Published var isQuick = false
    @Published var sheet: Sheet?
    @Published var toast: Toast?
    @Published var problem: String?

    struct ReminderList: Identifiable, Equatable {
        let id: String
        let name: String
        let canEdit: Bool
    }

    let store: KitchenStore
    private let reminders = AppleReminders()
    private var undo: (before: Kitchen, remote: (@MainActor () throws -> Void)?)?
    private var syncCount = 0

    init(store: KitchenStore = .current()) {
        self.store = store
        load()
    }

    var ranked: [SoupTask] { kitchen.ranked(now: now, quick: isQuick) }

    func load() {
        do {
            if let saved = try store.load() { kitchen = saved }
            loadProblem = nil
        } catch {
            loadProblem = error.localizedDescription
        }
    }

    /// Moves the clock along, and the day with it.
    func tick() {
        now = .now
        guard loadProblem == nil else { return }
        var next = kitchen
        next.rollOver(now: now)
        commit(next)
    }

    // MARK: Saving

    @discardableResult
    private func commit(_ next: Kitchen) -> Bool {
        guard loadProblem == nil else { return false }
        guard next != kitchen else { return true }
        do {
            try store.save(next)
            kitchen = next
            WidgetCenter.shared.reloadAllTimelines()
            return true
        } catch {
            problem = "Couldn’t save: \(error.localizedDescription)"
            return false
        }
    }

    /// Makes a change that can be undone.
    @discardableResult
    private func change(_ toast: Toast? = nil, _ body: (inout Kitchen) -> Void) -> Bool {
        now = .now
        let before = kitchen
        var next = kitchen
        next.rollOver(now: now)
        body(&next)
        guard commit(next) else { return false }
        undo = toast?.canUndo == true ? (before, nil) : nil
        self.toast = toast
        return true
    }

    private func attempt(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            return true
        } catch {
            problem = error.localizedDescription
            syncSoon()
            return false
        }
    }

    func undoLast() {
        guard let last = undo else { return }
        undo = nil
        toast = nil
        guard attempt({ try last.remote?() }) else { return }
        isHappy = false
        commit(last.before)
        syncSoon()
    }

    // MARK: Cooking

    func start(_ task: SoupTask) { change { $0.start(task.id, now: self.now) } }

    func stop() { change(Toast(text: "Stopped. Your time so far is kept.")) { $0.stop(now: self.now) } }

    func finish(_ task: SoupTask, offersFix: Bool = true) {
        var undoRemote: (@MainActor () throws -> Void)?
        if let link = task.reminder {
            guard attempt({ try reminders.setCompleted(link.id, true) }) else { return }
            if !link.repeats { undoRemote = { [reminders] in try reminders.setCompleted(link.id, false) } }
        }
        // Finishing a repeating reminder moves it to its next date, which can't be undone from here.
        let canUndo = task.reminder?.repeats != true
        let expected = kitchen.estimate(task)
        var outcome: Kitchen.Outcome?
        let saved = change(Toast(text: "", canUndo: canUndo)) {
            outcome = $0.finish(task.id, now: self.now)
        }
        guard saved, let outcome else { return }
        undo?.remote = undoRemote
        var text = "\(outcome.item.ingredient.name) added."
        if let minutes = outcome.item.minutes { text += " Took \(Wording.duration(minutes))." }
        let fixable = offersFix && outcome.item.minutes != nil
        toast = Toast(text: text, fix: fixable ? outcome.item : nil, canUndo: canUndo)
        isHappy = true
        if let doubtful = outcome.doubtful, offersFix {
            sheet = .fix(outcome.item, suggestion: expected, ranFor: doubtful)
        }
        syncSoon()
    }

    func calmDown() { isHappy = false }

    func fixTime(_ item: Finished, _ minutes: Int) {
        change(Toast(text: "Saved. The next estimate will use it.")) { $0.fixTime(of: item.id, to: minutes) }
    }

    func serve() { change { $0.serve(now: self.now) } }

    // MARK: Putting off

    enum Delay { case laterToday, days(Int) }

    func hide(_ task: SoupTask, _ delay: Delay, countsAsSkip: Bool = true, freshStart: Bool = false) {
        let date = switch delay {
        case .laterToday: Date.now.addingTimeInterval(3 * 3600)
        case .days(let count): Day(.now).adding(count).start()
        }
        change(Toast(text: "Back \(Wording.back(date, now: .now)).", canUndo: true)) {
            $0.hide(task.id, until: date, countsAsSkip: countsAsSkip, now: self.now)
            if freshStart { $0.resetSkips(task.id) }
        }
    }

    func letGo(_ task: SoupTask) {
        let text = task.reminder == nil ? "Let go. That counts as a decision." : "Let go here. It’s still in Reminders."
        change(Toast(text: text, canUndo: true)) { $0.letGo(task.id, now: self.now) }
    }

    func delete(_ task: SoupTask) {
        change(Toast(text: "Deleted.", canUndo: true)) { $0.letGo(task.id, now: self.now) }
    }

    func bringBack(_ task: SoupTask) { change { $0.bringBack(task.id) } }

    func shrink(_ task: SoupTask, to step: String) {
        isQuick = false
        change { $0.shrink(task.id, to: step, now: self.now) }
    }

    func pin(_ task: SoupTask) {
        isQuick = false
        change { $0.pin(task.id, now: self.now) }
    }

    // MARK: Adding and editing

    /// `listID` is a Reminders list, or nil to keep the task in this app.
    /// Returns false when nothing was saved, so the form can stay open.
    func add(_ task: SoupTask, to listID: String?) -> Bool {
        var task = task
        task.made = .now
        if let listID, let list = lists.first(where: { $0.id == listID }) {
            task.repeats = .never
            task.kind = kitchen.use(ofList: listID) == .work ? .work : .personal
            guard attempt({
                let id = try reminders.add(to: listID, TaskEdit(from: nil, to: task))
                task.reminder = ReminderLink(id: id, listID: listID, listName: list.name)
            }) else { return false }
        }
        let saved = change(Toast(text: "Saved.")) {
            $0.add(task, now: self.now)
            $0.saveTo = listID
            // Saving to a list that was turned off would make the task vanish.
            if let listID, $0.use(ofList: listID) == .off { $0.listUses[listID] = .personal }
        }
        syncSoon()
        return saved
    }

    func save(_ task: SoupTask) -> Bool {
        guard let old = kitchen.task(task.id) else {
            problem = "That task is no longer on your list."
            return false
        }
        if let link = old.reminder {
            guard attempt({ try reminders.edit(link.id, TaskEdit(from: old, to: task)) }) else { return false }
        }
        let saved = change(Toast(text: "Saved.")) { $0.replace(task) }
        syncSoon()
        return saved
    }

    // MARK: Apple Reminders

    func connectReminders() async {
        do {
            try await reminders.connect()
        } catch {
            problem = error.localizedDescription
        }
        await sync()
    }

    func setUse(ofList id: String, _ use: ListUse) {
        change {
            $0.listUses[id] = use
            if use == .off, $0.saveTo == id { $0.saveTo = nil }
        }
        syncSoon()
    }

    func syncSoon() { Task { await sync() } }

    func sync() async {
        syncCount += 1
        let mine = syncCount
        let found = await reminders.fetch()
        // A newer request will bring fresher answers.
        guard mine == syncCount else { return }
        access = reminders.access
        lists = reminders.lists.map {
            ReminderList(id: $0.calendarIdentifier, name: $0.title, canEdit: $0.allowsContentModifications)
        }
        guard let found, loadProblem == nil else { return }
        now = .now
        var next = kitchen
        next.sync(with: found, now: now)
        commit(next)
    }

    // MARK: Backup

    func backup() throws -> Data { try KitchenStore.encode(kitchen) }

    /// Replaces everything here. The old file is kept beside the new one.
    func restore(_ data: Data) {
        do {
            let restored = try KitchenStore.decode(data)
            try store.setAside()
            try store.save(restored)
            loadProblem = nil
            kitchen = restored
            undo = nil
            isQuick = false
            WidgetCenter.shared.reloadAllTimelines()
            tick()
            toast = Toast(text: "Backup restored.")
            syncSoon()
        } catch let error as StoreProblem {
            problem = error.localizedDescription
        } catch is DecodingError {
            problem = "That file isn’t a Soup of the Day backup. Nothing was changed."
        } catch {
            problem = "Couldn’t restore it: \(error.localizedDescription)"
        }
    }

    func startFresh() {
        do {
            try store.setAside()
            try store.save(Kitchen())
            loadProblem = nil
            kitchen = Kitchen()
            syncSoon()
        } catch {
            problem = "Couldn’t start fresh: \(error.localizedDescription)"
        }
    }
}
