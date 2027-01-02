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

    var body: some View {
        if original == nil {
            SheetPage(title: "Add a task") { form }
        } else {
            form
                .scrollContentBackground(.hidden)
                .background(Tone.page)
                .navigationTitle("Edit task")
        }
    }

    private var form: some View {
        LookForm {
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
            Section("Due") {
                HStack(spacing: 6) {
                    // A repeating reminder needs a date to repeat from.
                    if original?.reminder?.repeats != true { dateButton("No date", nil) }
                    dateButton("Today", 0)
                    dateButton("Tomorrow", 1)
                    dateButton("In a week", 7)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                if task.due != nil {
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
        .scrollDismissesKeyboard(.immediately)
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

    private func dateButton(_ name: String, _ days: Int?) -> some View {
        let day = days.map { Day(.now).adding($0) }
        return Button(name) {
            isTyping = false
            if let day { date = day.start() } else { task.dueMinute = nil }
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
