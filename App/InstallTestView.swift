import EventKit
import SwiftUI
import UserNotifications
import WidgetKit

struct InstallTestView: View {
    @State private var title = ""
    @State private var saved: SavedTask?
    @State private var saveError: String?
    @State private var reminderStatus = "Arrives 10 seconds after you tap."
    @State private var calendarStatus = "Counts today’s events. Nothing leaves your phone."
    @State private var showsReminders = false
    @FocusState private var isTyping: Bool

    private let store = TaskStore.current()
    private let eventStore = EKEventStore()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                taskSection
                section("Notification", detail: reminderStatus) {
                    Button("Send a test notification") { Task { await sendReminder() } }
                        .buttonStyle(SoupButton())
                }
                section("Calendar", detail: calendarStatus) {
                    Button("Check my calendar") { Task { await checkCalendar() } }
                        .buttonStyle(SoupButton())
                }
                section("Apple Reminders", detail: "Uses your real reminders. Edits here change them everywhere.") {
                    Button("Open my reminders") { showsReminders = true }
                        .buttonStyle(SoupButton())
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.linen)
        .foregroundStyle(Color.iron)
        .onAppear(perform: load)
        .sheet(isPresented: $showsReminders) { RemindersView() }
    }

    private var header: some View {
        HStack(spacing: 16) {
            PotView().frame(width: 108, height: 90)
            VStack(alignment: .leading, spacing: 4) {
                Text("Install test")
                    .font(.system(.title, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Text(renewalText)
                    .font(.subheadline)
                    .foregroundStyle(Color.mutedInk)
            }
        }
    }

    private var renewalText: String {
        guard let date = InstallInfo.expirationDate else { return "No renewal date found." }
        return "Renew before \(date.formatted(.dateTime.weekday(.wide).month().day().hour().minute()))."
    }

    private var taskSection: some View {
        section("Widget", detail: store.isShared
            ? "Save a task, then add the Soup of the Day widget to your Home Screen."
            : "The app and widget can’t share data on this install.") {
            TextField("Type any task", text: $title)
                .focused($isTyping)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.mutedInk.opacity(0.5)))
                .accessibilityIdentifier("taskField")
            Button("Save task", action: save)
                .buttonStyle(SoupButton())
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if let saveError {
                Text(saveError).font(.subheadline).foregroundStyle(Color.clay)
            }
            if let saved {
                HStack(alignment: .top, spacing: 16) {
                    TaskCard(title: saved.title)
                        .padding(14)
                        .frame(width: 150, height: 150)
                        .background(Color.linen, in: RoundedRectangle(cornerRadius: 24))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your widget should match this.")
                        Text("Saved \(saved.savedAt.formatted(date: .abbreviated, time: .shortened))")
                            .foregroundStyle(Color.mutedInk)
                            .accessibilityIdentifier("savedAt")
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    private func section<Content: View>(
        _ heading: String, detail: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(heading)
                .font(.system(.title3, design: .serif))
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Color.mutedInk)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.enamel, in: RoundedRectangle(cornerRadius: 12))
    }

    private func load() {
        do {
            saved = try store.load()
        } catch {
            saveError = "Couldn’t read the saved task: \(error.localizedDescription)"
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let task = SavedTask(title: trimmed, savedAt: .now)
        do {
            try store.save(task)
            saved = task
            saveError = nil
            title = ""
            isTyping = false
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            saveError = "Couldn’t save: \(error.localizedDescription)"
        }
    }

    private func sendReminder() async {
        let center = UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                reminderStatus = "Notifications are off. Turn them on in Settings, under Soup of the Day."
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "Soup’s on"
            content.body = "Notifications work on this iPhone."
            content.sound = .default
            try await center.add(UNNotificationRequest(
                identifier: "test",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
            ))
            reminderStatus = "On its way. Lock your phone and wait 10 seconds."
        } catch {
            reminderStatus = "Couldn’t schedule it: \(error.localizedDescription)"
        }
    }

    private func checkCalendar() async {
        do {
            guard try await eventStore.requestFullAccessToEvents() else {
                calendarStatus = "Calendar access is off. Turn it on in Settings, under Soup of the Day."
                return
            }
            let start = Calendar.current.startOfDay(for: .now)
            guard let end = Calendar.current.date(byAdding: .day, value: 1, to: start) else { return }
            let count = eventStore.events(
                matching: eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
            ).count
            calendarStatus = count == 1 ? "Found 1 event today." : "Found \(count) events today."
        } catch {
            calendarStatus = "Couldn’t read it: \(error.localizedDescription)"
        }
    }
}

struct SoupButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.enamel)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Color.sage, in: RoundedRectangle(cornerRadius: 8))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}
