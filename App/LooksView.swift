import SwiftUI

/// Picks a look. Each picture shows a sample day.
struct LooksView: View {
    @EnvironmentObject private var model: KitchenModel

    private static let plan = [
        ["time": "2:15", "label": "Schedule the dentist", "dur": "13 min", "kind": "next"],
        ["time": "2:30", "label": "Finish the update", "dur": "1 h", "kind": "task"],
        ["time": "3:30", "label": "School pickup", "dur": "30 min", "kind": "busy"],
        ["time": "4:00", "label": "Water the plants", "dur": "5 min", "kind": "task"],
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your tasks and finished days stay the same in every style.")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(Look.allCases) { look in
                        Button { model.wear(look) } label: { card(look) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(look.name). \(look.details.about)")
                            .accessibilityAddTraits(look == model.look ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
            .padding(22)
        }
        .modifier(PlainPage(title: "Style"))
    }

    private func card(_ look: Look) -> some View {
        let isOn = look == model.look
        return VStack(alignment: .leading, spacing: 3) {
            art(look)
                .aspectRatio(SceneView.space.width / SceneView.space.height, contentMode: .fit)
            HStack(alignment: .firstTextBaseline) {
                Text(look.name).lettering(.smallBold)
                Spacer(minLength: 0)
                if isOn { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            Text(look.details.about)
                .lettering(.small)
                .foregroundStyle(Tone.muted)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isOn ? Tone.selected : Tone.field)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isOn ? Tone.ink : Tone.line, lineWidth: isOn ? 2 : 1))
        .contentShape(Rectangle())
    }

    /// A number of tasks that shows each one well.
    private func sample(_ look: Look) -> [Ingredient] {
        let all: [Ingredient] = [.carrot, .tomato, .onion, .mushroom, .herb, .potato, .carrot, .herb]
        let count = switch look {
        case .soup: 3
        case .night: 8
        case .bold, .handheld: 4
        default: 6
        }
        return Array(all.prefix(count))
    }

    @ViewBuilder
    private func art(_ look: Look) -> some View {
        if look.isSoup {
            KitchenScene(items: sample(look), mood: .awake)
        } else {
            SceneView(look: look, items: sample(look), day: Day(year: 2027, month: 1, day: 8), size: .small, plan: Self.plan)
        }
    }
}

/// The plain look's home: today's schedule, without a picture.
struct PlainDayView: View {
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        let outlook = model.outlook, done = model.kitchen.pot.items
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if model.kitchen.isOff(at: model.now) {
                    Text("Your schedule is clear until you’re back.")
                } else {
                    if !done.isEmpty { Text(doneText(done)).foregroundStyle(Tone.muted) }
                    if outlook.slots.isEmpty { Text("Nothing else planned today.").foregroundStyle(Tone.muted) }
                    ForEach(outlook.slots) { slot in
                        row(slot.time.start.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()), slot.title,
                            Int((slot.time.duration / 60).rounded()), isBusy: slot.isBusy,
                            isNext: !slot.isBusy && slot.title == model.ranked.first?.title)
                    }
                    if !outlook.late.isEmpty {
                        Text("Doesn’t fit today").foregroundStyle(Tone.muted).padding(.top, 4)
                        ForEach(outlook.late) { row("", $0.title, model.kitchen.remaining($0, now: model.now), isBusy: false, isNext: false) }
                    }
                }
            }
            .lettering(.small)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
        }
    }

    private func doneText(_ done: [Finished]) -> String {
        let names = done.suffix(2).reversed().map(\.title).joined(separator: ", ")
        return "Done today: \(names)\(done.count > 2 ? " and \(done.count - 2) more" : "")"
    }

    private func row(_ time: String, _ title: String, _ minutes: Int, isBusy: Bool, isNext: Bool) -> some View {
        HStack(spacing: 10) {
            Text(time).foregroundStyle(Tone.muted).frame(minWidth: 44, alignment: .trailing)
            HStack {
                Text(title).lineLimit(2)
                Spacer(minLength: 8)
                Text(Wording.duration(max(1, minutes))).fixedSize()
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 42)
            .foregroundStyle(isNext ? Tone.onPrimary : isBusy ? Tone.muted : Tone.ink)
            .background(isNext ? Tone.primary : isBusy ? Tone.selected : Tone.clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(isBusy ? Tone.clear : Tone.line, lineWidth: 1))
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
extension Kitchen {
    /// A busy day, for the screen tests.
    static var sample: Kitchen {
        var kitchen = Kitchen()
        func finished(_ count: Int) -> [Finished] {
            (0..<count).map { Finished(title: "Task \($0 + 1)", ingredient: Ingredient.allCases[$0 % 6], minutes: 10, at: .now) }
        }
        kitchen.pot.items = finished(5)
        kitchen.book = (1...4).map { Soup(day: Day(.now).adding(-$0), items: finished($0 * 2)) }
        kitchen.tasks = ["Call the dentist", "Water the plants"].map { SoupTask(title: $0, made: .now) }
        return kitchen
    }
}
#endif
