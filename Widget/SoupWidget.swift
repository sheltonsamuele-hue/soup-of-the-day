import SwiftUI
import WidgetKit

struct TaskEntry: TimelineEntry {
    let date: Date
    let title: String
    var detail: String?
    /// Set while a task is being worked on.
    var startedAt: Date?
    var pot = Soup(day: Day(.now))
    var look = Look.soup
}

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
            var dates = [Date.now]
            while dates.count < 12 { dates.append(kitchen.nextChange(after: dates[dates.count - 1])) }
            return dates.map { entry(kitchen, at: $0) }
        } catch {
            return [TaskEntry(date: .now, title: "Couldn’t read your tasks")]
        }
    }

    private func entry(_ kitchen: Kitchen, at date: Date) -> TaskEntry {
        var kitchen = kitchen
        kitchen.rollOver(now: date)
        guard let task = kitchen.ranked(now: date).first else {
            return TaskEntry(date: date, title: kitchen.look.nothingLeft, pot: kitchen.pot, look: kitchen.look)
        }
        let run = kitchen.run.flatMap { $0.taskID == task.id ? $0 : nil }
        return TaskEntry(
            date: date, title: task.title, detail: Wording.due(task, now: date),
            startedAt: run?.startedAt.addingTimeInterval(-task.spent), pot: kitchen.pot, look: kitchen.look
        )
    }
}

struct TaskCard: View {
    let entry: TaskEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            art
            Spacer(minLength: 0)
            Text(entry.title)
                .lettering(.widgetTask)
                .foregroundStyle(Tone.ink)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
            Group {
                if let start = entry.startedAt {
                    Text("\(entry.look.working) \(Text(start, style: .timer))")
                } else if let detail = entry.detail {
                    Text(detail)
                }
            }
            .lettering(.caption)
            .foregroundStyle(Tone.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dressed(in: entry.look)
    }

    @ViewBuilder
    private var art: some View {
        let items = entry.pot.items.map(\.ingredient)
        switch entry.look {
        case .soup: PotView(items: items).frame(width: 84, height: 52)
        case .plain: EmptyView()
        default:
            SceneView(look: entry.look, items: items, day: entry.pot.day, size: .small)
                .frame(width: 69, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: min(entry.look.radius, 10)))
        }
    }
}

@main
struct SoupWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SoupWidget", provider: TaskProvider()) { entry in
            TaskCard(entry: entry).containerBackground(entry.look.color(.page), for: .widget)
        }
        .configurationDisplayName("Current task")
        .description("Shows the one task to do next.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
