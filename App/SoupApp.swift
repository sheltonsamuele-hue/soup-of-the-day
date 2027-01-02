import EventKit
import SwiftUI
import UserNotifications

@main
struct SoupApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model: KitchenModel
    @Environment(\.scenePhase) private var phase
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    init() {
        #if DEBUG
        // Screen tests start from an empty list.
        if ProcessInfo.processInfo.arguments.contains("-startEmpty") {
            let store = KitchenStore.current()
            try? FileManager.default.removeItem(at: store.fileURL)
            try? FileManager.default.removeItem(at: store.directory.appendingPathComponent("task.json"))
            if ProcessInfo.processInfo.arguments.contains("-sampleDay") { try? store.save(.sample) }
        }
        #endif
        _model = StateObject(wrappedValue: KitchenModel.shared)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let problem = model.loadProblem {
                    RecoveryView(reason: problem)
                } else {
                    HomeView()
                }
            }
            .environmentObject(model)
            .dressed(in: model.look)
            .preferredColorScheme(model.look.isDark ? .dark : .light)
            .alert("That didn’t work", isPresented: .init(
                get: { model.problem != nil && model.sheet == nil }, set: { if !$0 { model.problem = nil } }
            )) {
                Button("OK") {}
            } message: {
                Text(model.problem ?? "")
            }
            .onChange(of: phase, initial: true) {
                guard phase == .active else { return }
                model.tick()
                model.syncSoon()
                Task { await model.refreshAccess() }
            }
            .onOpenURL { url in
                guard url == DeepLink.add, model.loadProblem == nil else { return }
                switch model.sheet {
                case nil, .book, .settings, .timeOff, .later: model.sheet = .add
                // Something may be half typed there, so leave it be.
                default: break
                }
            }
            .onReceive(ticker) { _ in model.tick() }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
                model.syncSoon()
                model.calendarChanged()
            }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        NoticeCenter.registerButtons()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // The timer's own notice is only there for its buttons.
        completionHandler(notification.request.identifier == NoticeCenter.runningID ? [.list] : [.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let content = response.notification.request.content
        let taskID = (content.userInfo["task"] as? String).flatMap(UUID.init(uuidString:))
        let action = NoticeCenter.Action(rawValue: response.actionIdentifier)
        let style = Notice.Style(rawValue: content.categoryIdentifier)
        Task { @MainActor in
            let model = KitchenModel.shared
            if let action, let taskID {
                await model.handle(action, taskID: taskID)
            } else if style == .review {
                model.sheet = .day
            } else if style == .overload, let task = model.kitchen.task(taskID) {
                model.sheet = .help(task, over: model.overload?.over)
            }
            completionHandler()
        }
    }
}
