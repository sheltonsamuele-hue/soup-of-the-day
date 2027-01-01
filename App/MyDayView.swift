import SwiftUI

struct MyDayView: View {
    @EnvironmentObject private var model: KitchenModel

    var body: some View {
        SheetPage(title: "My day") {
            List {
                let outlook = model.outlook
                Section {
                    if model.kitchen.isOff(at: model.now) {
                        Text("You’re off, so nothing is planned.")
                    } else if outlook.slots.isEmpty {
                        Text("Nothing planned for the rest of today.")
                    }
                    if !model.kitchen.isOff(at: model.now) {
                        ForEach(outlook.slots) { slot($0) }
                    }
                } header: {
                    Text("Rest of today")
                } footer: {
                    Text(free)
                }
                if !outlook.late.isEmpty, !model.kitchen.isOff(at: model.now) {
                    Section("Due, but there’s no room left today") {
                        ForEach(outlook.late) { task in
                            HStack {
                                Text(task.title)
                                Spacer()
                                Button("Get help") { model.sheet = .help(task, over: nil) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                Section {
                    NavigationLink("Close out the day") { ReviewView() }
                    NavigationLink("Hours and block-outs") { HoursView() }
                    NavigationLink("Calendar") { CalendarChoiceView() }
                    NavigationLink("Reminders and nudges") { NoticesView() }
                    NavigationLink("People who can help") { HelpersView() }
                }
            }
        }
    }

    private var free: String {
        let today = Day(model.now)
        let work = model.kitchen.freeMinutes(.work, on: today, now: model.now, busy: model.busy)
        let personal = model.kitchen.freeMinutes(.personal, on: today, now: model.now, busy: model.busy)
        return "Free today: \(Wording.duration(work)) for work, \(Wording.duration(personal)) for personal. This leaves a small buffer."
    }

    private func slot(_ slot: Slot) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(slot.time.start.formatted(date: .omitted, time: .shortened))
                .font(.subheadline)
                .foregroundStyle(Color.mutedInk)
                .frame(minWidth: 70, alignment: .trailing)
            // Busy time differs by its symbol as well as its color.
            if slot.isBusy { Image(systemName: "calendar").foregroundStyle(Color.mutedInk).accessibilityHidden(true) }
            Text(slot.title).foregroundStyle(slot.isBusy ? Color.mutedInk : Color.iron)
            Spacer()
            Text(Wording.duration(max(1, Int((slot.time.duration / 60).rounded()))))
                .font(.subheadline)
                .foregroundStyle(Color.mutedInk)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Gives pages pushed inside a sheet the same look.
struct PlainPage: ViewModifier {
    let title: String

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Color.linen)
            .foregroundStyle(Color.iron)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Picks a time of day, kept as minutes after midnight.
struct MinutePicker: View {
    let title: String
    @Binding var minute: Int

    var body: some View {
        DatePicker(title, selection: Binding(
            get: { Day(.now).date(atMinute: minute) },
            set: {
                let parts = Calendar.soup.dateComponents([.hour, .minute], from: $0)
                minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        ), displayedComponents: .hourAndMinute)
    }
}

struct HoursView: View {
    @EnvironmentObject private var model: KitchenModel
    @State private var block = BlockOut(day: Day(.now), hours: Hours(start: 720, end: 780))
    @State private var date = Date.now

    private var upcoming: [BlockOut] {
        model.kitchen.plan.blocks
            .filter { $0.isWeekly || $0.day >= Day(model.now) }
            .sorted { ($0.day, $0.hours.start) < ($1.day, $1.hours.start) }
    }

    var body: some View {
        Form {
            Section("Work hours") {
                MinutePicker(title: "From", minute: model.plan(\.work.start))
                MinutePicker(title: "To", minute: model.plan(\.work.end))
                HStack(spacing: 4) {
                    ForEach(1...7, id: \.self) { day in
                        let isOn = model.kitchen.plan.workDays.contains(day)
                        Button(Calendar.soup.veryShortWeekdaySymbols[day - 1]) {
                            model.changePlan { if isOn { $0.workDays.remove(day) } else { $0.workDays.insert(day) } }
                        }
                        .buttonStyle(PlainButton(isOn: isOn))
                        .accessibilityLabel(Calendar.soup.weekdaySymbols[day - 1])
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                if !model.kitchen.plan.work.isValid { warning }
            }
            Section("Personal task hours, every day") {
                MinutePicker(title: "From", minute: model.plan(\.personal.start))
                MinutePicker(title: "To", minute: model.plan(\.personal.end))
                if !model.kitchen.plan.personal.isValid { warning }
            }
            Section("Block out time") {
                TextField("Name, if you like", text: $block.name)
                DatePicker("Day", selection: $date, in: Day(.now).start()..., displayedComponents: .date)
                MinutePicker(title: "From", minute: $block.hours.start)
                MinutePicker(title: "To", minute: $block.hours.end)
                Toggle("Every week", isOn: $block.isWeekly)
                if !block.hours.isValid { warning }
                Button("Add block-out") {
                    var new = block
                    new.id = UUID()
                    new.day = Day(date)
                    new.name = new.name.trimmingCharacters(in: .whitespaces)
                    model.changePlan { $0.blocks.append(new) }
                    block.name = ""
                }
                .disabled(!block.hours.isValid)
            }
            if !upcoming.isEmpty {
                Section("Blocked out") {
                    ForEach(upcoming) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name.isEmpty ? "Blocked out" : item.name)
                                Text(detail(item)).font(.subheadline).foregroundStyle(Color.mutedInk)
                            }
                            Spacer()
                            Button("Remove") { model.changePlan { $0.blocks.removeAll { $0.id == item.id } } }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Remove \(item.name.isEmpty ? "block-out" : item.name)")
                        }
                    }
                }
            }
        }
        .modifier(PlainPage(title: "Hours and block-outs"))
    }

    private var warning: some View {
        Text("The end has to be later than the start.").font(.subheadline).foregroundStyle(Color(hex: 0x8C3B22))
    }

    private func detail(_ item: BlockOut) -> String {
        let day = item.day.start()
        let when = item.isWeekly ? "Every \(day.formatted(.dateTime.weekday(.wide)))"
            : day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let start = item.day.date(atMinute: item.hours.start).formatted(date: .omitted, time: .shortened)
        let end = item.day.date(atMinute: item.hours.end).formatted(date: .omitted, time: .shortened)
        return "\(when), \(start) to \(end)"
    }
}

struct CalendarChoiceView: View {
    @EnvironmentObject private var model: KitchenModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                switch model.calendarAccess {
                case .unknown:
                    Button("Connect my calendar") { Task { await model.connectCalendar() } }
                case .denied:
                    Button("Open the Settings app") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                case .granted:
                    if model.calendars.isEmpty { Text("No calendars found.") }
                    ForEach(model.calendars) { calendar in
                        Toggle(calendar.name, isOn: Binding(
                            get: { !model.kitchen.plan.calendarsOff.contains(calendar.id) },
                            set: { isOn in
                                model.changePlan {
                                    if isOn { $0.calendarsOff.remove(calendar.id) } else { $0.calendarsOff.insert(calendar.id) }
                                }
                            }
                        ))
                    }
                }
            } footer: {
                Text(model.calendarAccess == .denied
                     ? "Access is off. Turn it on in the Settings app to count your events."
                     : "Events in these calendars count as busy. All-day events, free time and declined invitations don’t. Your calendar is never changed.")
            }
        }
        .modifier(PlainPage(title: "Calendar"))
    }
}

struct NoticesView: View {
    @EnvironmentObject private var model: KitchenModel
    @Environment(\.openURL) private var openURL
    @State private var newTime = 780

    private var times: [Int] { model.kitchen.plan.reminders.sorted() }

    var body: some View {
        Form {
            switch model.noticeAccess {
            case .unknown:
                Section {
                    Button("Turn on notifications") { Task { await model.connectNotices() } }
                } footer: {
                    Text("Nothing below can reach you until this is on.")
                }
            case .denied:
                Section {
                    Button("Open the Settings app") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } footer: {
                    Text("Notifications are off. Turn them on in the Settings app.")
                }
            case .granted:
                EmptyView()
            }
            Section {
                ForEach(times, id: \.self) { time in
                    HStack {
                        Text(name(time))
                        Spacer()
                        Button("Remove") { model.changePlan { $0.reminders.removeAll { $0 == time } } }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(name(time))")
                    }
                }
                if times.count < Plan.mostReminders {
                    MinutePicker(title: "New reminder", minute: $newTime)
                    Button("Add \(name(newTime))") { model.changePlan { $0.reminders.append(newTime) } }
                        .disabled(times.contains(newTime))
                }
            } header: {
                Text("Daily reminders")
            } footer: {
                Text("\(times.count) of \(Plan.mostReminders) set. Each one shows your next task. Time off silences them all.")
            }
            Section {
                Toggle("When my calendar has a gap", isOn: model.plan(\.nudgesInGaps))
                Toggle("When there’s more than fits", isOn: model.plan(\.warnsOfOverload))
                Toggle("To close out the day", isOn: Binding(
                    get: { model.kitchen.plan.reviewAt != nil },
                    set: { isOn in model.changePlan { $0.reviewAt = isOn ? 1230 : nil } }
                ))
                if model.kitchen.plan.reviewAt != nil {
                    MinutePicker(title: "Close out at", minute: Binding(
                        get: { model.kitchen.plan.reviewAt ?? 1230 },
                        set: { minute in model.changePlan { $0.reviewAt = minute } }
                    ))
                }
            } header: {
                Text("Nudges")
            } footer: {
                Text("Gap nudges come right after an event or block-out ends, twice a day at most, and only when a task fits.")
            }
        }
        .modifier(PlainPage(title: "Reminders and nudges"))
    }

    private func name(_ minute: Int) -> String {
        Day(.now).date(atMinute: minute).formatted(date: .omitted, time: .shortened)
    }
}

struct HelpersView: View {
    @EnvironmentObject private var model: KitchenModel
    @State private var name = ""
    @State private var kind = Kind.personal

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name).textContentType(.name)
                Picker("Helps with", selection: $kind) {
                    ForEach(Kind.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                Button("Add") {
                    model.changePlan { $0.helpers.insert(Helper(name: trimmed, kind: kind), at: 0) }
                    name = ""
                }
                .disabled(trimmed.isEmpty)
            } footer: {
                Text("The app drafts a message to them when there’s too much. You choose how to send it, and nothing goes out on its own.")
            }
            if !model.kitchen.plan.helpers.isEmpty {
                Section {
                    ForEach(model.kitchen.plan.helpers) { helper in
                        HStack {
                            Text(helper.name)
                            Spacer()
                            Text(helper.kind.name).foregroundStyle(Color.mutedInk)
                            Button("Remove") { model.changePlan { $0.helpers.removeAll { $0.id == helper.id } } }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Remove \(helper.name)")
                        }
                    }
                }
            }
        }
        .modifier(PlainPage(title: "People who can help"))
    }
}

/// A short look back at what got done, and a gentle place for what's left.
struct ReviewView: View {
    @EnvironmentObject private var model: KitchenModel

    private var open: [SoupTask] {
        let today = Day(model.now)
        return model.kitchen.ranked(now: model.now).filter { $0.due.map { $0 <= today } ?? false }
    }

    private var tomorrow: SoupTask? {
        let date = Day(model.now).adding(1).date(atMinute: 540)
        let waiting = Set(open.map(\.id))
        return model.kitchen.ranked(now: date).first { !waiting.contains($0.id) }
    }

    var body: some View {
        List {
            Section {
                PotView(items: model.kitchen.pot.items.map(\.ingredient), mood: .happy)
                    .frame(height: 140)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                if model.kitchen.pot.items.isEmpty {
                    Text("A quiet day. The pot will be here tomorrow.")
                } else {
                    Text("Today you made \(model.kitchen.pot.name.lowercased()).")
                    ForEach(model.kitchen.pot.items) { Text($0.title) }
                }
            }
            if !open.isEmpty {
                Section("Still open. What should happen?") {
                    ForEach(open) { task in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(task.title)
                            HStack(spacing: 8) {
                                Button("Tomorrow") { model.hide(task, .days(1), countsAsSkip: false) }
                                Button("In a week") { model.hide(task, .days(7), countsAsSkip: false) }
                                Button("Let it go") { model.letGo(task) }
                            }
                            .buttonStyle(PlainButton())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        }
                    }
                }
            }
            if let tomorrow {
                Section("First up tomorrow") { Text(tomorrow.title) }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let toast = model.toast { ToastView(toast: toast).padding(.bottom, 8) }
        }
        .modifier(PlainPage(title: "Close out the day"))
    }
}

struct TimeOffView: View {
    @EnvironmentObject private var model: KitchenModel
    @State private var date = Day(.now).adding(3).start()

    private struct Choice: Identifiable {
        let id: String
        let until: Date
        let warning: String?
    }

    /// Each warning shows once, at the shortest break that causes it.
    private var choices: [Choice] {
        let now = model.now, today = Day(now)
        var seen: Set<UUID> = []
        return [
            ("1 hour", now.addingTimeInterval(3600)), ("3 hours", now.addingTimeInterval(3 * 3600)),
            ("Rest of today", today.adding(1).start()), ("Through tomorrow", today.adding(2).start()),
        ].map { name, until in
            let task = model.squeezed(by: until)
            let isNew = task.map { seen.insert($0.id).inserted } ?? false
            return Choice(id: name, until: until, warning: isNew ? task.map(warning) : nil)
        }
    }

    private func warning(_ task: SoupTask) -> String {
        "“\(task.title)” may not fit before it’s due if you take this long or longer."
    }

    var body: some View {
        SheetPage(title: "Take time off") {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Everything goes quiet, and this time won’t count as free.")
                    ForEach(choices) { choice in
                        Button(choice.id) { take(until: choice.until) }.buttonStyle(PlainButton())
                        if let warning = choice.warning {
                            Text(warning).font(.subheadline).foregroundStyle(Color.mutedInk)
                        }
                    }
                    DatePicker("Back on", selection: $date, in: Day(.now).adding(1).start()..., displayedComponents: .date)
                        .padding(.top, 8)
                    if let task = model.squeezed(by: Day(date).start()) {
                        Text(warning(task)).font(.subheadline).foregroundStyle(Color.mutedInk)
                    }
                    Button("Rest until \(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))") {
                        take(until: Day(date).start())
                    }
                    .buttonStyle(SoupButton())
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func take(until date: Date) {
        model.sheet = nil
        model.takeOff(until: date)
    }
}
