import EventKit
import SwiftUI

struct RemindersView: View {
    @StateObject private var reminders = AppleReminders()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var newTitle = ""
    @State private var editing: AppleTask?
    @State private var justDone: AppleTask?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Group {
                switch reminders.access {
                case .granted: list
                case .unknown:
                    message("See, add, edit and check off your reminders here. Changes show up in Apple’s Reminders app too. Nothing is ever deleted.",
                            button: "Connect Reminders") { run { try await reminders.connect() } }
                case .denied:
                    message("Reminders access is off. Turn it on in Settings to see your list here.",
                            button: "Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
            .background(Color.linen)
            .foregroundStyle(Color.iron)
            .navigationTitle("Reminders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } }
            }
        }
        .tint(Color.sage)
        .task { await reminders.reload() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
            Task { await reminders.reload() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await reminders.reload() }
        }
        .onChange(of: reminders.listID) { Task { await reminders.reload() } }
        .sheet(item: $editing) { task in
            EditReminderView(task: task) { edit in run { try await reminders.edit(task.id, edit) } }
        }
        .alert("That didn’t work", isPresented: .init(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(problem ?? "")
        }
    }

    private var list: some View {
        List {
            Section {
                Picker("List", selection: $reminders.listID) {
                    Text("All lists").tag(String?.none)
                    ForEach(reminders.lists, id: \.calendarIdentifier) { Text($0.title).tag(Optional($0.calendarIdentifier)) }
                }
                HStack {
                    TextField("Add a reminder", text: $newTitle)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .accessibilityIdentifier("newReminder")
                    Button("Add", action: add)
                        .disabled(trimmedTitle.isEmpty)
                        .accessibilityIdentifier("addReminder")
                }
            }
            if let justDone {
                Section {
                    HStack {
                        Text("Done: \(justDone.title)").lineLimit(2)
                        Spacer()
                        // A repeating reminder moves to its next date, which can't be undone from here.
                        if !justDone.isRepeating {
                            Button("Undo") {
                                run { try await reminders.setCompleted(justDone.id, false); self.justDone = nil }
                            }
                        }
                    }
                }
            }
            Section {
                if reminders.tasks.isEmpty { Text("Nothing to do here.").foregroundStyle(Color.mutedInk) }
                ForEach(reminders.tasks) { row($0) }
            }
        }
        .scrollContentBackground(.hidden)
        .buttonStyle(.borderless)
    }

    private func row(_ task: AppleTask) -> some View {
        HStack(spacing: 8) {
            Button {
                run { try await reminders.setCompleted(task.id, true); justDone = task }
            } label: {
                Image(systemName: "circle").font(.title2).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Complete \(task.title)")
            Button { editing = task } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title).foregroundStyle(Color.iron)
                    Text(detail(task)).font(.subheadline).foregroundStyle(Color.mutedInk)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(task.title), \(detail(task))")
            .accessibilityHint("Edits this reminder")
        }
        .disabled(!task.canEdit)
    }

    private func detail(_ task: AppleTask) -> String {
        var parts = [task.listName]
        if let date = task.dueDate {
            parts.insert(date.formatted(date: .abbreviated, time: task.hasTime ? .shortened : .omitted), at: 0)
        }
        if task.importance != .none { parts.append("\(task.importance.name) priority") }
        if task.isRepeating { parts.append("Repeats") }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func message(_ text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(text)
            Button(button, action: action).buttonStyle(SoupButton())
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var trimmedTitle: String { newTitle.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func add() {
        let title = trimmedTitle
        guard !title.isEmpty else { return }
        run {
            try await reminders.add(title: title)
            newTitle = ""
        }
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        Task { @MainActor in
            do { try await work() } catch { problem = error.localizedDescription }
        }
    }
}

struct EditReminderView: View {
    let task: AppleTask
    let save: (TaskEdit) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var importance: Importance
    @State private var hasDate: Bool
    @State private var date: Date

    init(task: AppleTask, save: @escaping (TaskEdit) -> Void) {
        self.task = task
        self.save = save
        _title = State(initialValue: task.title)
        _importance = State(initialValue: task.importance)
        _hasDate = State(initialValue: task.due != nil)
        _date = State(initialValue: task.dueDate ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title, axis: .vertical).accessibilityIdentifier("editTitle")
                // Reminders needs a date to repeat from.
                Toggle("Due date", isOn: $hasDate).disabled(task.isRepeating)
                if hasDate {
                    DatePicker("Due", selection: $date,
                               displayedComponents: task.hasTime ? [.date, .hourAndMinute] : .date)
                }
                Picker("Priority", selection: $importance) {
                    ForEach(Importance.allCases) { Text($0.name).tag($0) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.linen)
            .navigationTitle("Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(edit)
                        dismiss()
                    }
                    .disabled(trimmedTitle.isEmpty)
                }
            }
        }
        .tint(Color.sage)
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var edit: TaskEdit {
        var edit = TaskEdit()
        if title != task.title { edit.title = trimmedTitle }
        if importance != task.importance { edit.importance = importance }
        if !hasDate, task.due != nil { edit.due = .clear }
        if hasDate, task.due == nil || date != task.dueDate { edit.due = .set(date, hasTime: task.hasTime) }
        return edit
    }
}
