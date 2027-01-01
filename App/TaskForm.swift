import SwiftUI

/// Adds a task, or edits one when it is given.
struct TaskForm: View {
    let original: SoupTask?

    @EnvironmentObject private var model: KitchenModel
    @Environment(\.dismiss) private var dismiss
    @State private var task: SoupTask
    @State private var date: Date
    @State private var listID: String?
    @FocusState private var isTyping: Bool

    init(task: SoupTask?) {
        original = task
        var start = task ?? SoupTask(title: "", made: .now)
        if task == nil { start.guess = 15 }
        _task = State(initialValue: start)
        _date = State(initialValue: start.due?.start() ?? .now)
    }

    private var title: String { task.title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isReminder: Bool { original?.reminder != nil || (original == nil && listID != nil) }
    private var guesses: [Int] { Array(Set([5, 15, 30, 60, 120, 240] + [task.guess].compactMap { $0 })).sorted() }

    private var hasDue: Binding<Bool> {
        Binding(get: { task.due != nil }, set: { task.due = $0 ? Day(date) : nil; if !$0 { task.dueMinute = nil } })
    }

    var body: some View {
        if original == nil {
            SheetPage(title: "Add a task") { form }
        } else {
            form
                .scrollContentBackground(.hidden)
                .background(Color.linen)
                .navigationTitle("Edit task")
        }
    }

    private var form: some View {
        Form {
            Section {
                TextField("What needs doing?", text: $task.title, axis: .vertical)
                    .focused($isTyping)
                    .accessibilityIdentifier("titleField")
                    // A return means done, not a second line.
                    .onChange(of: task.title) { _, new in
                        guard new.contains("\n") else { return }
                        task.title = new.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
                        isTyping = false
                    }
            }
            Section {
                // A repeating reminder needs a date to repeat from.
                Toggle("Due date", isOn: hasDue).disabled(original?.reminder?.repeats == true)
                if task.due != nil {
                    HStack(spacing: 8) {
                        quickDate("Today", 0)
                        quickDate("Tomorrow", 1)
                        quickDate("In a week", 7)
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .onChange(of: date) { _, new in if task.due != nil { task.due = Day(new) } }
                }
                if !isReminder {
                    Picker("Repeat", selection: $task.repeats) {
                        ForEach(Repeats.allCases) { Text($0.name).tag($0) }
                    }
                }
            }
            Section("How long do you think?") {
                Picker("Time", selection: $task.guess) {
                    Text("Not sure").tag(Int?.none)
                    ForEach(guesses, id: \.self) { Text(Wording.duration($0)).tag(Optional($0)) }
                }
            }
            Section("Importance") {
                Picker("Importance", selection: $task.weight) {
                    ForEach(Weight.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if !isReminder {
                Section("Type") {
                    Picker("Type", selection: $task.kind) {
                        ForEach(Kind.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            if original == nil, !model.lists.isEmpty {
                Section {
                    Picker("Save to", selection: $listID) {
                        Text("This app").tag(String?.none)
                        ForEach(model.lists.filter(\.canEdit)) { Text("Reminders: \($0.name)").tag(Optional($0.id)) }
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(title.isEmpty)
            }
        }
        .onAppear {
            guard original == nil else { return }
            listID = model.lists.first { $0.canEdit && $0.id == model.kitchen.saveTo }?.id
            isTyping = true
        }
    }

    private func quickDate(_ name: String, _ days: Int) -> some View {
        let day = Day(.now).adding(days)
        return Button(name) {
            date = day.start()
            task.due = day
        }
        .buttonStyle(PlainButton(isOn: task.due == day))
        .accessibilityAddTraits(task.due == day ? .isSelected : [])
    }

    private func save() {
        guard !title.isEmpty else { return }
        var task = task
        task.title = title
        if original == nil {
            if model.add(task, to: listID) { model.sheet = nil }
        } else if model.save(task) {
            dismiss()
        }
    }
}
