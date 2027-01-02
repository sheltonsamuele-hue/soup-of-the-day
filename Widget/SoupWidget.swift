import SwiftUI
import WidgetKit

struct TaskProvider: TimelineProvider {
    func placeholder(in context: Context) -> TaskEntry {
        let items = [Ingredient.carrot, .herb, .tomato].map { Finished(title: "", ingredient: $0, at: .now) }
        return TaskEntry(date: .now, title: "Your next task", pot: Soup(day: Day(.now), items: items))
    }

    func getSnapshot(in context: Context, completion: @escaping (TaskEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entries()[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TaskEntry>) -> Void) {
        // The app asks for a refresh whenever something changes.
        // In between, tasks saved for later come back on their own.
        completion(Timeline(entries: entries(), policy: .atEnd))
    }

    private func entries() -> [TaskEntry] {
        let store = KitchenStore.current()
        guard store.isShared else { return [TaskEntry(date: .now, title: "Sharing isn’t working")] }
        do {
            guard let kitchen = try store.load() else { return [TaskEntry(date: .now, title: "Add a task in the app")] }
            return TaskEntry.upcoming(kitchen, from: .now)
        } catch {
            return [TaskEntry(date: .now, title: "Couldn’t read your tasks")]
        }
    }
}

struct TaskWidgetView: View {
    let entry: TaskEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(entry.title).privacySensitive().containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            LockCard(entry: entry).containerBackground(.clear, for: .widget)
        default:
            TaskCard(entry: entry, isWide: family == .systemMedium)
                .containerBackground(entry.look.color(.page), for: .widget)
        }
    }
}

struct SoupWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SoupWidget", provider: TaskProvider()) { TaskWidgetView(entry: $0) }
            .configurationDisplayName("Current task")
            .description("Shows the one task to do next.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct StillEntry: TimelineEntry { let date: Date }

struct StillProvider: TimelineProvider {
    func placeholder(in context: Context) -> StillEntry { StillEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (StillEntry) -> Void) { completion(StillEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StillEntry>) -> Void) {
        completion(Timeline(entries: [StillEntry(date: .now)], policy: .never))
    }
}

/// A Lock Screen button that opens the app ready to type a new task.
struct AddWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AddWidget", provider: StillProvider()) { _ in
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "plus").font(.system(size: 24, weight: .semibold))
            }
            .accessibilityElement()
            .accessibilityLabel("Add a task")
            .widgetURL(DeepLink.add)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Add a task")
        .description("Opens the app ready to type.")
        .supportedFamilies([.accessoryCircular])
    }
}

@main
struct SoupWidgets: WidgetBundle {
    var body: some Widget {
        SoupWidget()
        AddWidget()
    }
}
