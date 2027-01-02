import UserNotifications

/// Hands the planned notices to iOS.
@MainActor
final class NoticeCenter {
    enum Access { case unknown, granted, denied }

    enum Action: String { case start, skip, done, stop }

    static let runningID = "running"

    private let center = UNUserNotificationCenter.current()
    private(set) var access = Access.unknown
    private var scheduled: [Notice] = []
    private var round = 0

    /// The buttons also show up on a paired Apple Watch.
    static func registerButtons() {
        func button(_ action: Action, _ title: String) -> UNNotificationAction {
            UNNotificationAction(identifier: action.rawValue, title: title)
        }
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(
                identifier: Notice.Style.task.rawValue,
                actions: [button(.start, "Start"), button(.skip, "Skip for now"), button(.done, "Done")], intentIdentifiers: []
            ),
            UNNotificationCategory(
                identifier: Notice.Style.running.rawValue,
                actions: [button(.done, "Done"), button(.stop, "Stop")], intentIdentifiers: []
            ),
        ])
    }

    func connect() async throws {
        access = try await center.requestAuthorization(options: [.alert, .sound]) ? .granted : .denied
    }

    func updateAccess() async {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: access = .granted
        case .notDetermined: access = .unknown
        default: access = .denied
        }
    }

    /// Replaces everything scheduled before. Does nothing when the plan is the same.
    func schedule(_ notices: [Notice]) async {
        guard access == .granted, notices != scheduled else { return }
        scheduled = notices
        round += 1
        let mine = round
        center.removeAllPendingNotificationRequests()
        for notice in notices {
            do {
                try await center.add(request(for: notice))
            } catch {
                // Try the whole plan again at the next chance.
                if mine == round { scheduled = [] }
            }
            // A newer plan has taken over.
            guard mine == round else { return }
        }
    }

    /// While a task is being timed, its Done and Stop buttons stay in Notification Center.
    func showRunning(_ task: SoupTask?, title: String) async {
        guard access == .granted, let task else {
            center.removeDeliveredNotifications(withIdentifiers: [Self.runningID])
            return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = task.title
        content.categoryIdentifier = Notice.Style.running.rawValue
        content.userInfo = ["task": task.id.uuidString]
        try? await center.add(UNNotificationRequest(identifier: Self.runningID, content: content, trigger: nil))
    }

    private func request(for notice: Notice) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.sound = .default
        content.categoryIdentifier = notice.style.rawValue
        if let id = notice.taskID { content.userInfo = ["task": id.uuidString] }
        let parts = switch notice.when {
        case .daily(let minute): DateComponents(hour: minute / 60, minute: minute % 60)
        case .at(let date): Calendar.soup.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        }
        var repeats = false
        if case .daily = notice.when { repeats = true }
        return UNNotificationRequest(
            identifier: notice.id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeats)
        )
    }
}
