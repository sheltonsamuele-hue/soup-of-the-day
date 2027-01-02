import AppIntents
import Foundation

/// What a button outside the app can do, on a notification or the widget.
enum TaskAction: String { case start, skip, done, stop }

/// A button on the widget.
///
/// `LiveActivityIntent` is here for one reason: iOS runs it in the app, not in the widget.
/// Only the app may change what's saved, and only the app can reach Reminders.
struct TaskButton: LiveActivityIntent {
    static var title: LocalizedStringResource = "Update a task"
    static var isDiscoverable = false

    @Parameter(title: "Action") var action: String
    @Parameter(title: "Task") var taskID: String

    init() {}

    init(_ action: TaskAction, _ id: UUID) {
        self.action = action.rawValue
        taskID = id.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        if let action = TaskAction(rawValue: action), let id = UUID(uuidString: taskID) {
            await KitchenModel.shared.handle(action, taskID: id)
        }
        #endif
        return .result()
    }
}
