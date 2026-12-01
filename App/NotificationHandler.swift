import Foundation
import UserNotifications
import FastingCore

/// Handles taps on Stillfast's notifications, including the Start fast button on reminders,
/// and shows notifications as banners even while the app is open.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()

    /// Called after a fast is started from a reminder, so the screen can refresh.
    var onChange: (() -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == Reminders.startAction else { return }
        FastStore.startFast(goalSeconds: ScheduleStore.load().goalSeconds)
        await MainActor.run { onChange?() }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
