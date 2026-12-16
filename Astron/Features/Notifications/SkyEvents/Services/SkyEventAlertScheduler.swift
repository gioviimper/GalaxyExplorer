import Foundation
import UserNotifications

/// Manage only sky-event alerts. Planet facts share the same notification center.
@MainActor
struct SkyEventAlertScheduler {
    private let center = UNUserNotificationCenter.current()
    private let prefix = "sky-event-"

    private func removePending() async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
    }

    func replaceAlerts(with events: [SkyEvent]) async throws {
        await removePending()
        let authorization = await center.notificationSettings().authorizationStatus
        if authorization == .authorized || authorization == .provisional {
            for event in events {
                try Task.checkCancellation()
                let content = UNMutableNotificationContent()
                content.title = event.title
                content.body =
                    "A viewing opportunity near your saved location begins in about an hour. Open Astron for the time and source. Weather and obstructions may affect visibility."
                content.sound = .default
                content.threadIdentifier = "sky-events"
                content.userInfo = ["skyEvent": try JSONEncoder().encode(event)]
                let delay = event.startsAt.timeIntervalSinceNow - 3600
                guard delay > 0 else { continue }
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: delay, repeats: false)
                try await center.add(
                    UNNotificationRequest(
                        identifier: prefix + event.id, content: content, trigger: trigger))
            }
        }
    }

    func removeAll() async {
        await removePending()
        let delivered = await center.deliveredNotifications()
        center.removeDeliveredNotifications(
            withIdentifiers: delivered.map { $0.request.identifier }.filter { $0.hasPrefix(prefix) })
    }
}
