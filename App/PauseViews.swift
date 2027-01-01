import SwiftUI

/// Put a task off. After two skips it asks what would help instead.
struct LaterView: View {
    let task: SoupTask
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        let isCheckIn = task.skips >= 2
        SheetPage(title: isCheckIn ? "Skipped a few times" : "Not now") {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if isCheckIn {
                        Text("“\(task.title)” keeps getting put off. What would help?")
                        NavigationLink("Shrink it to a tiny first step") { ShrinkView(task: task) }
                        Button("Bring it back in a week") { close { model.hide(task, .days(7), freshStart: true) } }
                        Button("Let it go") { close { model.letGo(task) } }
                        Button("Just skip it again") { close { model.hide(task, .laterToday) } }
                    } else {
                        Text("It will come back on its own.").foregroundStyle(Color.mutedInk)
                        Button("Later today") { close { model.hide(task, .laterToday) } }
                        Button("Tomorrow") { close { model.hide(task, .days(1)) } }
                        Button("In a week") { close { model.hide(task, .days(7)) } }
                    }
                }
                .buttonStyle(PlainButton())
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func close(_ action: () -> Void) {
        model.sheet = nil
        action()
    }
}

struct StuckView: View {
    let task: SoupTask
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        SheetPage(title: "What’s in the way?") {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    NavigationLink("It’s too big") { ShrinkView(task: task) }
                    Button("I’m waiting on someone") {
                        model.sheet = nil
                        model.hide(task, .days(2), countsAsSkip: false)
                    }
                    NavigationLink("I need help") { HelpView(task: task) }
                }
                .buttonStyle(PlainButton())
                .padding(22)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ShrinkView: View {
    let task: SoupTask
    @EnvironmentObject private var model: KitchenModel
    @State private var step = ""
    @FocusState private var isTyping: Bool

    private var trimmed: String { step.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("What’s the smallest first step?")
                TextField("Find the phone number", text: $step)
                    .textFieldStyle(.roundedBorder)
                    .focused($isTyping)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .accessibilityIdentifier("stepField")
                Text("This step comes next. The full task stays on your list.")
                    .font(.subheadline)
                    .foregroundStyle(Color.mutedInk)
                Button("Do this first", action: save).buttonStyle(SoupButton()).disabled(trimmed.isEmpty)
            }
            .padding(22)
        }
        .background(Color.linen)
        .foregroundStyle(Color.iron)
        .navigationTitle("Start tiny")
        .onAppear { isTyping = true }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        model.sheet = nil
        model.shrink(task, to: trimmed)
    }
}

/// Drafts a message. The person picks who gets it and sends it.
struct HelpView: View {
    let task: SoupTask
    var over: Int?
    @EnvironmentObject private var model: KitchenModel
    @State private var message = ""

    private var helper: Helper? { model.kitchen.plan.helper(for: task.kind) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let over { Text("You’re \(Wording.duration(over)) over. Handing off “\(task.title)” would help most.") }
                if let helper { Text("Message for \(helper.name)").font(.headline) }
                TextField("Message", text: $message, axis: .vertical)
                    .lineLimit(5...12)
                    .textFieldStyle(.roundedBorder)
                ShareLink(item: message) { Text(helper.map { "Send to \($0.name)" } ?? "Choose who to ask") }
                    .buttonStyle(SoupButton())
                    .disabled(message.isEmpty)
                Text("You pick the app and send it yourself. Save people who can help in My day.")
                    .font(.subheadline)
                    .foregroundStyle(Color.mutedInk)
            }
            .padding(22)
        }
        .background(Color.linen)
        .foregroundStyle(Color.iron)
        .navigationTitle("Ask for help")
        .onAppear {
            guard message.isEmpty else { return }
            var reason = "I’m short on time."
            if let due = Wording.due(task, now: model.now) {
                let start = due.hasPrefix("Was") ? "It w" : "It’s d"
                reason = "\(start)\(due.dropFirst()), and I’m short on time."
            }
            let time = Wording.duration(model.kitchen.estimate(task))
            message = "Hi\(helper.map { " \($0.name)" } ?? ""), could you help me with “\(task.title)”? \(reason) I expect it to take about \(time). Could you take it on, or part of it?"
        }
    }
}

struct FixTimeView: View {
    let item: Finished
    let ranFor: Int?
    @EnvironmentObject private var model: KitchenModel
    @State private var text: String
    @FocusState private var isTyping: Bool

    init(item: Finished, suggestion: Int, ranFor: Int?) {
        self.item = item
        self.ranFor = ranFor
        _text = State(initialValue: String(suggestion))
    }

    private var minutes: Int? { Int(text).flatMap { (1...1440).contains($0) ? $0 : nil } }

    var body: some View {
        SheetPage(title: "Fix the time") {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let ranFor {
                        Text("The timer ran for \(Wording.duration(ranFor)), so it may have been left on. That time wasn’t saved.")
                    }
                    Text("How many minutes did “\(item.title)” really take?")
                    TextField("Minutes", text: $text)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .focused($isTyping)
                        .accessibilityIdentifier("minutesField")
                    Button("Save time") {
                        guard let minutes else { return }
                        model.sheet = nil
                        model.fixTime(item, minutes)
                    }
                    .buttonStyle(SoupButton())
                    .disabled(minutes == nil)
                }
                .padding(22)
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { isTyping = true }
    }
}
