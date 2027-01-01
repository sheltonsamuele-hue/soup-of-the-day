import SwiftUI

struct TaskListView: View {
    @EnvironmentObject private var model: KitchenModel

    private var ready: [SoupTask] { model.kitchen.ranked(now: model.now) }
    private var later: [SoupTask] {
        let readyIDs = Set(ready.map(\.id))
        return model.kitchen.tasks
            .filter { !$0.isLetGo && !readyIDs.contains($0.id) }
            .sorted { ($0.hiddenUntil ?? .distantPast) < ($1.hiddenUntil ?? .distantPast) }
    }
    private var letGo: [SoupTask] { model.kitchen.tasks.filter(\.isLetGo) }

    var body: some View {
        SheetPage(title: "All tasks") {
            List {
                if ready.isEmpty && later.isEmpty { Text("No tasks yet.") }
                if !ready.isEmpty { Section { ForEach(ready) { row($0) } } }
                if !later.isEmpty { Section("Saved for later") { ForEach(later) { row($0) } } }
                if !letGo.isEmpty {
                    Section("Let go here, still in Reminders") {
                        ForEach(letGo) { task in
                            HStack {
                                Text(task.title)
                                Spacer()
                                Button("Bring back") { model.bringBack(task) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let toast = model.toast { ToastView(toast: toast).padding(.bottom, 8) }
            }
        }
    }

    private func row(_ task: SoupTask) -> some View {
        HStack(spacing: 8) {
            Button { model.finish(task, offersFix: false) } label: {
                Image(systemName: "circle").font(.title2).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Finish \(task.title)")
            NavigationLink { TaskForm(task: task) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                    Text(detail(task)).font(.subheadline).foregroundStyle(Color.mutedInk)
                }
            }
            Menu {
                Button("Do this next", systemImage: "arrow.up") {
                    model.sheet = nil
                    model.pin(task)
                }
                if task.reminder == nil {
                    Button("Delete", systemImage: "trash", role: .destructive) { model.delete(task) }
                } else {
                    Button("Let go here", systemImage: "leaf") { model.letGo(task) }
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("More for \(task.title)")
        }
        .buttonStyle(.borderless)
    }

    private func detail(_ task: SoupTask) -> String {
        var parts: [String] = []
        if let date = task.hiddenUntil, date > model.now { parts.append("Back \(Wording.back(date, now: model.now))") }
        parts.append(Wording.due(task, now: model.now) ?? "No due date")
        parts.append(Wording.duration(model.kitchen.estimate(task)))
        if task.repeats != .never { parts.append("Repeats \(task.repeats.rawValue)") }
        if let link = task.reminder {
            if link.repeats { parts.append("Repeats") }
            parts.append("Reminders: \(link.listName)")
        } else {
            parts.append(task.kind.name)
        }
        return parts.joined(separator: ", ")
    }
}
