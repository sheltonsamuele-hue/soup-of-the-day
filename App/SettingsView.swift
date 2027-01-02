import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: KitchenModel
    @Environment(\.openURL) private var openURL
    @State private var backup: BackupFile?
    @State private var isPicking = false

    var body: some View {
        SheetPage(title: "Settings") {
            LookForm {
                Section {
                    NavigationLink { LooksView() } label: { LabeledContent("Style", value: model.look.name) }
                }
                Section {
                    reminders
                } header: {
                    Text("Apple Reminders")
                } footer: {
                    Text(remindersNote)
                }
                Section {
                    Text("Your hours, calendar, reminders and helpers are in My day.")
                }
                Section {
                    Text("Say “Add a task in Soup”, “What’s next in Soup” or “Finish my task in Soup”.")
                } header: {
                    Text("Siri")
                } footer: {
                    Text("You can include a date, such as “call the dentist tomorrow at 3”. The Shortcuts app has more, and the Lock Screen has an Add button under widgets.")
                }
                Section {
                    Button("Save a backup") {
                        do {
                            backup = BackupFile(data: try model.backup())
                        } catch {
                            model.problem = "Couldn’t make a backup: \(error.localizedDescription)"
                        }
                    }
                    Button("Restore a backup") { isPicking = true }
                } header: {
                    Text("Backup")
                } footer: {
                    Text("A backup holds your tasks, times and finished days. Save one to iCloud Drive now and then, and use it to move to another iPhone.")
                }
                Section {
                    LabeledContent("Renew before", value: renewal)
                    if !model.store.isShared { Text("The widget can’t see your tasks on this install.") }
                } header: {
                    Text("This install")
                } footer: {
                    Text("Press Run in Xcode on your Mac to renew. Your tasks stay.")
                }
            }
            .fileExporter(
                isPresented: .init(get: { backup != nil }, set: { if !$0 { backup = nil } }),
                document: backup, contentType: .json, defaultFilename: "Soup backup \(Day(.now).text)"
            ) { result in
                if case .failure(let error) = result { model.problem = "Couldn’t save the backup: \(error.localizedDescription)" }
            }
        }
        .modifier(BackupPicker(isPicking: $isPicking))
    }

    private var renewal: String {
        InstallInfo.expirationDate?.formatted(.dateTime.weekday(.abbreviated).month().day().hour().minute()) ?? "Unknown"
    }

    private var remindersNote: String {
        switch model.access {
        case .granted: "Tasks from these lists join the ranking. Changes here show up in Reminders too. Nothing is ever deleted from Reminders."
        case .unknown: "Your reminders join the ranking, and changes here show up in Apple’s app. Nothing is ever deleted from Reminders."
        case .denied: "Access is off. Turn it on in the Settings app to use your reminders here."
        }
    }

    @ViewBuilder
    private var reminders: some View {
        switch model.access {
        case .unknown:
            Button("Connect Reminders") { Task { await model.connectReminders() } }
        case .denied:
            Button("Open the Settings app") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .granted:
            if model.lists.isEmpty { Text("No lists found.") }
            ForEach(model.lists) { list in
                Picker(list.name, selection: Binding(
                    get: { model.kitchen.use(ofList: list.id) }, set: { model.setUse(ofList: list.id, $0) }
                )) {
                    ForEach(ListUse.allCases) { Text($0.name).tag($0) }
                }
            }
        }
    }
}
