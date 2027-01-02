import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        VStack(spacing: 0) {
            header
            scene
                .frame(minHeight: 96, maxHeight: .infinity)
                .overlay(alignment: .top) {
                    if let toast = model.toast, model.sheet == nil { ToastView(toast: toast).padding(.top, 8) }
                }
            panel
            tabs
        }
        .background(Tone.page)
        .foregroundStyle(Tone.ink)
        // Typing in a sheet shouldn't squash the screen behind it.
        .ignoresSafeArea(.keyboard)
        .sensoryFeedback(.success, trigger: model.isHappy) { _, isHappy in isHappy }
        .task(id: model.isHappy) {
            guard model.isHappy else { return }
            try? await Task.sleep(for: .seconds(2.2))
            if !Task.isCancelled { model.calmDown() }
        }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .add: TaskForm(task: nil)
            case .list: TaskListView()
            case .book: BookView()
            case .settings: SettingsView()
            case .day: MyDayView()
            case .timeOff: TimeOffView()
            case .help(let task, let over): SheetPage(title: "Ask for help") { HelpView(task: task, over: over) }
            case .later(let task): LaterView(task: task)
            case .stuck(let task): StuckView(task: task)
            case .fix(let item, let suggestion, let ranFor): FixTimeView(item: item, suggestion: suggestion, ranFor: ranFor)
            }
        }
    }

    private var look: Look { model.look }

    @ViewBuilder
    private var scene: some View {
        let pot = model.kitchen.pot, count = pot.items.count
        let items = pot.items.map(\.ingredient)
        switch look {
        case .soup:
            KitchenScene(items: items, mood: isOff ? .asleep : model.isHappy ? .happy : .awake)
        case .plain:
            PlainDayView()
        default:
            SceneView(look: look, items: items, day: pot.day, isAsleep: isOff)
                .accessibilityElement()
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel("\(look.name), \(count) \(count == 1 ? "task" : "tasks") done today")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(look.dayName(Day(model.now)))
                    .lineLimit(2)
                    .lettering(.heading)
                    .accessibilityAddTraits(.isHeader)
                Text(summary)
                    .lettering(.small)
                    .foregroundStyle(Tone.muted)
                    .accessibilityIdentifier("summary")
            }
            Spacer()
            if !isOff {
                Button("Time off") { model.sheet = .timeOff }
                    .buttonStyle(PlainButton())
                    .fixedSize()
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }

    private var isOff: Bool { model.kitchen.isOff(at: model.now) }

    private var summary: String {
        var parts: [String] = []
        let done = model.kitchen.pot.items.count, free = model.freeToday
        if done > 0 { parts.append("\(done) done") }
        if !isOff, free > 0 { parts.append("\(Wording.duration(free)) free today") }
        if parts.isEmpty { return isOff ? "Time off" : "No free time left today" }
        return parts.joined(separator: ", ")
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let days = daysLeft {
                Text(days <= 0 ? "This app stops opening today. Renew it from your Mac."
                     : "Renew this app from your Mac \(days == 1 ? "by tomorrow" : "within \(days) days").")
                    .lettering(.small)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0xF6DCCB), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(Color(hex: 0x5C2A17))
            }
            if isOff, let back = model.kitchen.offUntil {
                message("Enjoy your time off", "It’s quiet until you’re back \(Wording.back(back, now: model.now)). Your tasks will be here.",
                        button: "I’m back") { model.comeBack() }
            } else if let task = model.ranked.first {
                current(task)
            } else if model.isQuick {
                message("Nothing fits in 15 minutes", "Your other tasks need longer.", button: "Show longer tasks") {
                    model.isQuick = false
                }
            } else {
                message(look.nothingLeft, "Everything is done or saved for later.", button: "Add a task") {
                    model.sheet = .add
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    /// Days until a free install stops opening, when that is soon.
    private var daysLeft: Int? {
        guard let date = InstallInfo.expirationDate else { return nil }
        let days = Day(date).days(after: Day(model.now))
        return days <= 2 ? days : nil
    }

    @ViewBuilder
    private func current(_ task: SoupTask) -> some View {
        let run = model.kitchen.run.flatMap { $0.taskID == task.id ? $0 : nil }
        Text(task.title)
            .lettering(task.title.count > 60 ? .longTask : .task)
            .lineLimit(5)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("currentTask")
        Group {
            if let run {
                Text("\(look.working) for \(Text(run.startedAt.addingTimeInterval(-task.spent), style: .timer)). About \(Wording.duration(model.kitchen.estimate(task))) expected.")
            } else {
                Text(Wording.reason(task, in: model.kitchen, now: model.now))
            }
        }
        .foregroundStyle(Tone.muted)
        .fixedSize(horizontal: false, vertical: true)
        if run == nil, let overload = model.overload {
            Button { model.sheet = .help(overload.task, over: overload.over) } label: {
                Text(Wording.overload(overload, now: model.now))
                    .lettering(.small)
                    .multilineTextAlignment(.leading)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0xF6DCCB), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(Color(hex: 0x5C2A17))
            }
            .buttonStyle(.plain)
        }
        if run != nil {
            Button(look.finishButton) { model.finish(task) }.buttonStyle(SoupButton())
        } else {
            Button("Start") { model.start(task) }.buttonStyle(SoupButton())
        }
        HStack(spacing: 8) {
            if run != nil {
                Button("Stop") { model.stop() }.buttonStyle(PlainButton())
            } else {
                Button("Not now") { model.sheet = .later(task) }.buttonStyle(PlainButton())
            }
            Button("I’m stuck") { model.sheet = .stuck(task) }.buttonStyle(PlainButton())
            Button("I have 15 min") { model.isQuick.toggle() }
                .buttonStyle(PlainButton(isOn: model.isQuick))
                .accessibilityAddTraits(model.isQuick ? .isSelected : [])
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    @ViewBuilder
    private func message(_ title: String, _ detail: String, button: String, action: @escaping () -> Void) -> some View {
        Text(title).lettering(.title).accessibilityAddTraits(.isHeader)
        Text(detail).foregroundStyle(Tone.muted)
        Button(button, action: action).buttonStyle(SoupButton())
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            tab("Add", "plus", .add)
            tab("All tasks", "list.bullet", .list)
            tab(look.details.tab, "book", .book)
            tab("My day", "clock", .day)
            tab("Settings", "gearshape", .settings)
        }
        .overlay(alignment: .top) { Rectangle().fill(Tone.line).opacity(0.6).frame(height: 1) }
    }

    private func tab(_ name: String, _ symbol: String, _ sheet: Sheet) -> some View {
        Button { model.sheet = sheet } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 20)).frame(height: 24)
                Text(name).lettering(.tab).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Tone.muted)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
