import SwiftUI
import WidgetKit

struct TaskEntry: TimelineEntry {
    let date: Date
    let title: String
}

struct TaskProvider: TimelineProvider {
    func placeholder(in context: Context) -> TaskEntry {
        TaskEntry(date: .now, title: "Your next task")
    }

    func getSnapshot(in context: Context, completion: @escaping (TaskEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TaskEntry>) -> Void) {
        // The app asks for a refresh whenever the task changes.
        completion(Timeline(entries: [currentEntry()], policy: .never))
    }

    private func currentEntry() -> TaskEntry {
        let store = TaskStore.current()
        let title: String
        if !store.isShared {
            title = "Sharing isn’t working"
        } else {
            do {
                title = try store.load()?.title ?? "Save a task in the app"
            } catch {
                title = "Couldn’t read the task"
            }
        }
        return TaskEntry(date: .now, title: title)
    }
}

@main
struct SoupWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SoupWidget", provider: TaskProvider()) { entry in
            TaskCard(title: entry.title)
                .containerBackground(Color.linen, for: .widget)
        }
        .configurationDisplayName("Current task")
        .description("Shows the one task to do next.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
