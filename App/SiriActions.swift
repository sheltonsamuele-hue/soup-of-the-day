import AppIntents
import Foundation

/// Something Siri should say went wrong.
struct SiriProblem: Error, CustomLocalizedStringResourceConvertible {
    let text: String
    var localizedStringResource: LocalizedStringResource { "\(text)" }
}

enum BreakLength: String, AppEnum {
    case oneHour, threeHours, today, tomorrow

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Time off"
    static var caseDisplayRepresentations: [BreakLength: DisplayRepresentation] = [
        .oneHour: "1 hour", .threeHours: "3 hours", .today: "Rest of today", .tomorrow: "Through tomorrow",
    ]

    func end(from now: Date) -> Date {
        switch self {
        case .oneHour: now.addingTimeInterval(3600)
        case .threeHours: now.addingTimeInterval(3 * 3600)
        case .today: Day(now).adding(1).start()
        case .tomorrow: Day(now).adding(2).start()
        }
    }
}

// MARK: What Siri and Shortcuts can do

struct AddTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add a task"
    static var description = IntentDescription("Adds a task. You can include when it’s due, such as “call the dentist tomorrow at 3”.")

    @Parameter(title: "Task", requestValueDialog: "What needs doing?") var text: String

    static var parameterSummary: some ParameterSummary { Summary("Add \(\.$text)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.addSpoken(text)
        return .result(dialog: "\(reply)")
    }
}

// These say or change what's already on the list, so a locked iPhone asks to be unlocked first.

struct NextTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "What’s next"
    static var description = IntentDescription("Tells you the one task to do now.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.tellNext()
        return .result(dialog: "\(reply)")
    }
}

struct StartTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Start the next task"
    static var description = IntentDescription("Starts the timer on the task that’s next.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.startNext()
        return .result(dialog: "\(reply)")
    }
}

struct FinishTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Finish my task"
    static var description = IntentDescription("Checks off the task you started.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.finishStarted()
        return .result(dialog: "\(reply)")
    }
}

struct SkipTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Skip for now"
    static var description = IntentDescription("Puts the current task off until later today.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.skipCurrent()
        return .result(dialog: "\(reply)")
    }
}

struct TimeOffIntent: AppIntent {
    static var title: LocalizedStringResource = "Take time off"
    static var description = IntentDescription("Silences everything while you relax.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "How long", requestValueDialog: "For how long?") var length: BreakLength

    static var parameterSummary: some ParameterSummary { Summary("Take time off: \(\.$length)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let reply = try await KitchenModel.shared.rest(length)
        return .result(dialog: "\(reply)")
    }
}

/// These work with Siri, and in the Shortcuts app, as soon as the app is installed.
struct SoupShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: ["Add a task in \(.applicationName)", "Add a task to \(.applicationName)", "New task in \(.applicationName)"],
            shortTitle: "Add a task", systemImageName: "plus"
        )
        AppShortcut(
            intent: NextTaskIntent(),
            phrases: ["What's next in \(.applicationName)", "What is next in \(.applicationName)", "Next task in \(.applicationName)"],
            shortTitle: "What’s next", systemImageName: "list.bullet"
        )
        AppShortcut(
            intent: StartTaskIntent(),
            phrases: ["Start my task in \(.applicationName)", "Start the next task in \(.applicationName)"],
            shortTitle: "Start", systemImageName: "play"
        )
        AppShortcut(
            intent: FinishTaskIntent(),
            phrases: ["Finish my task in \(.applicationName)", "I'm done in \(.applicationName)"],
            shortTitle: "Done", systemImageName: "checkmark"
        )
        AppShortcut(
            intent: SkipTaskIntent(),
            phrases: ["Skip my task in \(.applicationName)", "Skip this task in \(.applicationName)"],
            shortTitle: "Skip for now", systemImageName: "forward"
        )
        AppShortcut(
            intent: TimeOffIntent(),
            phrases: ["Take time off in \(.applicationName)", "Take a break in \(.applicationName)"],
            shortTitle: "Time off", systemImageName: "moon"
        )
    }
}

// MARK: What Siri says back

@MainActor
extension KitchenModel {
    /// Siri can wake the app after hours away, so catch up first.
    private func wake() async throws {
        tick()
        await sync()
        if loadProblem != nil { throw SiriProblem(text: "Your tasks couldn’t be read. Open the app to fix that.") }
    }

    /// Siri says what went wrong, so the app doesn't need to show it again.
    private func check(_ worked: Bool) async throws {
        let reason = problem
        problem = nil
        await settle()
        if !worked { throw SiriProblem(text: reason ?? "That didn’t work.") }
    }

    private var upNext: String {
        guard let next = kitchen.ranked(now: now).first else { return "\(look.nothingLeft)." }
        return "Next is “\(next.title)”."
    }

    func addSpoken(_ text: String) async throws -> String {
        try await wake()
        let task = QuickTask.read(text, now: now)
        guard !task.title.isEmpty else { throw SiriProblem(text: "I didn’t catch a task.") }
        let list = lists.first { $0.canEdit && $0.id == kitchen.saveTo && kitchen.use(ofList: $0.id) != .off }
        var place = list.map { " to \($0.name)" } ?? ""
        var worked = add(task, to: list?.id, remembers: false)
        if !worked, list != nil {
            // Better here than nowhere.
            problem = nil
            worked = add(task, to: nil, remembers: false)
            place = " to this app only, because Reminders didn’t take it"
        }
        let over = toast?.overload
        toast = nil
        try await check(worked)
        var reply = "Added “\(task.title)”\(place)"
        if let due = Wording.due(task, now: now) { reply += ", \(due.startingLowercase)" }
        if let guess = task.guess { reply += ", about \(Wording.duration(guess))" }
        reply += "."
        if let over { reply += " That’s \(Wording.duration(over.over)) more than you have time for." }
        return reply
    }

    func tellNext() async throws -> String {
        try await wake()
        if kitchen.isOff(at: now), let back = kitchen.offUntil {
            return "You’re on time off. You’re back \(Wording.back(back, now: now))."
        }
        guard let task = kitchen.ranked(now: now).first else { return "\(look.nothingLeft)." }
        if kitchen.run?.taskID == task.id { return "You’re working on “\(task.title)”." }
        return "“\(task.title)”. \(Wording.reason(task, in: kitchen, now: now))"
    }

    func startNext() async throws -> String {
        try await wake()
        guard let task = kitchen.ranked(now: now).first else { return "\(look.nothingLeft)." }
        if kitchen.run?.taskID == task.id { return "You’re already working on “\(task.title)”." }
        start(task)
        try await check(kitchen.run?.taskID == task.id)
        return "Started “\(task.title)”."
    }

    func finishStarted() async throws -> String {
        try await wake()
        // Guessing which task was meant could check off the wrong one.
        guard let task = kitchen.task(kitchen.run?.taskID) else { return "You haven’t started a task. \(upNext)" }
        finish(task, offersFix: false)
        try await check(kitchen.run == nil)
        return "“\(task.title)” is done. \(upNext)"
    }

    func skipCurrent() async throws -> String {
        try await wake()
        guard let task = kitchen.ranked(now: now).first else { return "\(look.nothingLeft)." }
        hide(task, .laterToday)
        let back = kitchen.task(task.id)?.hiddenUntil
        try await check(back != nil)
        return "“\(task.title)” will be back \(Wording.back(back ?? now, now: now)). \(upNext)"
    }

    func rest(_ length: BreakLength) async throws -> String {
        try await wake()
        let end = length.end(from: now)
        takeOff(until: end)
        try await check(kitchen.offUntil == end)
        return "Enjoy your time off. You’re back \(Wording.back(end, now: now))."
    }
}
