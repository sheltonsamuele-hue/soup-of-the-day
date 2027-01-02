import SwiftUI
import WidgetKit

/// What the widget shows from one moment until the next.
struct TaskEntry: TimelineEntry {
    let date: Date
    let title: String
    var detail: String?
    /// Nil when there's nothing to start or finish.
    var taskID: UUID?
    /// Set while a task is being worked on.
    var startedAt: Date?
    var pot = Soup(day: Day(.now))
    var look = Look.soup
    var isResting = false
}

extension TaskEntry {
    init(_ kitchen: Kitchen, at date: Date) {
        var kitchen = kitchen
        kitchen.rollOver(now: date)
        if kitchen.isOff(at: date), let back = kitchen.offUntil {
            self.init(date: date, title: "Enjoy your time off", detail: "Back \(Wording.back(back, now: date))",
                      pot: kitchen.pot, look: kitchen.look, isResting: true)
        } else if let task = kitchen.ranked(now: date).first {
            let run = kitchen.run.flatMap { $0.taskID == task.id ? $0 : nil }
            self.init(date: date, title: task.title, detail: Wording.due(task, now: date), taskID: task.id,
                      startedAt: run?.startedAt.addingTimeInterval(-task.spent), pot: kitchen.pot, look: kitchen.look)
        } else {
            self.init(date: date, title: kitchen.look.nothingLeft, pot: kitchen.pot, look: kitchen.look)
        }
    }

    /// The next few changes that happen on their own, such as a task coming back.
    static func upcoming(_ kitchen: Kitchen, from now: Date) -> [TaskEntry] {
        var dates = [now]
        while dates.count < 12 { dates.append(kitchen.nextChange(after: dates[dates.count - 1])) }
        return dates.map { TaskEntry(kitchen, at: $0) }
    }
}

/// The Home Screen widget.
struct TaskCard: View {
    let entry: TaskEntry
    var isWide = false
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var hasBackground

    /// Tinted widgets and StandBy drop the background, so the look's own colors might not show up.
    private var isPlain: Bool { mode != .fullColor || !hasBackground }

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        art
                        Spacer(minLength: 0)
                        words
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let id = entry.taskID { wideButtons(id).frame(width: 104) }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 0) {
                        art
                        Spacer(minLength: 0)
                        if let id = entry.taskID { roundButton(id) }
                    }
                    Spacer(minLength: 0)
                    words
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dressed(in: entry.look)
    }

    private var ink: AnyShapeStyle { isPlain ? AnyShapeStyle(.primary) : AnyShapeStyle(Tone.ink) }
    private var muted: AnyShapeStyle { isPlain ? AnyShapeStyle(.secondary) : AnyShapeStyle(Tone.muted) }

    @ViewBuilder
    private var words: some View {
        Text(entry.title)
            .lettering(.widgetTask)
            .foregroundStyle(ink)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .invalidatableContent()
        Group {
            if let start = entry.startedAt {
                Text("\(entry.look.working) \(Text(start, style: .timer))")
            } else if let detail = entry.detail {
                Text(detail)
            }
        }
        .lettering(.caption)
        .foregroundStyle(muted)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    @ViewBuilder
    private var art: some View {
        let items = entry.pot.items.map(\.ingredient)
        // Tinting turns a picture into a solid block.
        if mode == .fullColor {
            switch entry.look {
            case .soup:
                PotView(items: items, mood: entry.isResting ? .asleep : .awake).frame(width: 84, height: 52)
            case .plain:
                EmptyView()
            default:
                SceneView(look: entry.look, items: items, day: entry.pot.day, isAsleep: entry.isResting, size: .small)
                    .frame(width: 69, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: min(entry.look.radius, 10)))
            }
        }
    }

    // MARK: Buttons

    private func roundButton(_ id: UUID) -> some View {
        let isRunning = entry.startedAt != nil
        return Button(intent: TaskButton(isRunning ? .done : .start, id)) {
            Image(systemName: isRunning ? "checkmark" : "play.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(isPlain ? AnyShapeStyle(.primary) : AnyShapeStyle(Tone.onPrimary))
                .frame(width: 36, height: 36)
                .background(isPlain ? Tone.clear : Tone.primary, in: Circle())
                .overlay { if isPlain { Circle().stroke(.primary, lineWidth: 1.5) } }
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRunning ? "Done" : "Start")
    }

    private func wideButtons(_ id: UUID) -> some View {
        let isRunning = entry.startedAt != nil
        return VStack(spacing: 8) {
            wideButton(isRunning ? "Done" : "Start", isRunning ? .done : .start, id, isMain: true)
            wideButton(isRunning ? "Stop" : "Later", isRunning ? .stop : .skip, id, isMain: false)
        }
    }

    private func wideButton(_ name: String, _ action: TaskAction, _ id: UUID, isMain: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: entry.look.radius)
        let isFilled = isMain && !isPlain
        return Button(intent: TaskButton(action, id)) {
            Text(name)
                .lettering(.smallBold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isFilled ? AnyShapeStyle(Tone.onPrimary) : ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(isFilled ? Tone.primary : Tone.clear, in: shape)
                .overlay {
                    if !isFilled { shape.stroke(isPlain ? AnyShapeStyle(.primary) : AnyShapeStyle(Tone.line), lineWidth: 1) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The Lock Screen widget. iOS picks the colors there.
struct LockCard: View {
    let entry: TaskEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(entry.title).font(.headline).lineLimit(2).minimumScaleFactor(0.8).privacySensitive()
            if let start = entry.startedAt {
                Text("\(entry.look.working) \(Text(start, style: .timer))").font(.caption).lineLimit(1)
            } else if let detail = entry.detail {
                Text(detail).font(.caption).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
