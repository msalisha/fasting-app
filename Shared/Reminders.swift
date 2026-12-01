import Foundation
import UserNotifications
import FastingCore

/// Stores the fasting schedule in the App Group (so the widget can read it) and mirrors it to
/// iCloud key-value storage, so it follows the user to their other devices.
enum ScheduleStore {
    private static let key = "fastingSchedule"

    static func load() -> FastingSchedule {
        guard let data = AppGroup.defaults.data(forKey: key),
              let schedule = try? JSONDecoder().decode(FastingSchedule.self, from: data)
        else { return FastingSchedule() }
        return schedule
    }

    static func save(_ schedule: FastingSchedule) {
        guard let data = try? JSONEncoder().encode(schedule) else { return }
        AppGroup.defaults.set(data, forKey: key)
        if isMainApp {
            NSUbiquitousKeyValueStore.default.set(data, forKey: key)
        }
    }

    /// Takes the iCloud copy if it differs from this device's. Returns true if anything changed.
    @discardableResult
    static func pullFromCloud() -> Bool {
        guard isMainApp,
              let data = NSUbiquitousKeyValueStore.default.data(forKey: key),
              data != AppGroup.defaults.data(forKey: key),
              (try? JSONDecoder().decode(FastingSchedule.self, from: data)) != nil
        else { return false }
        AppGroup.defaults.set(data, forKey: key)
        return true
    }

    /// iCloud key-value storage is only set up for the app, not the widget extension.
    private static var isMainApp: Bool {
        Bundle.main.bundleURL.pathExtension != "appex"
    }
}

/// All local notifications: goal reached, one hour to go, and scheduled start reminders.
/// `sync` clears what is pending and schedules exactly what the current state needs.
enum Reminders {
    /// App Group defaults keys for the Settings switches.
    static let goalReachedKey = "notifyGoalReached"
    static let hourBeforeKey = "notifyHourBefore"

    static let startCategory = "FAST_START"
    static let startAction = "START_FAST"

    private static let goalID = "fasting.goal-reached"
    private static let hourBeforeID = "fasting.hour-before"
    private static let startIDs = (1...7).map { "fasting.start.\($0)" }

    private static var notifyGoalReached: Bool {
        AppGroup.defaults.object(forKey: goalReachedKey) as? Bool ?? true
    }

    private static var notifyHourBefore: Bool {
        AppGroup.defaults.object(forKey: hourBeforeKey) as? Bool ?? false
    }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Adds the "Start fast" button to start reminders. Call once at app launch.
    static func registerCategories() {
        let start = UNNotificationAction(identifier: startAction, title: "Start fast", options: [.foreground])
        let category = UNNotificationCategory(identifier: startCategory, actions: [start], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func sync(with data: FastingData) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [goalID, hourBeforeID] + startIDs)

        if let fast = data.activeFast {
            if notifyGoalReached, fast.goalEnd.isAfter(.now) {
                schedule(goalID, at: fast.goalEnd,
                         title: "Goal reached",
                         body: "You've fasted for \(Format.goal(seconds: fast.goalSeconds)). End your fast whenever you're ready.")
            }
            let hourBefore = fast.goalEnd.addingTimeInterval(-3600)
            if notifyHourBefore, fast.goalSeconds > 2 * 3600, hourBefore.isAfter(.now) {
                schedule(hourBeforeID, at: hourBefore,
                         title: "One hour to go",
                         body: "You'll reach your \(Format.goal(seconds: fast.goalSeconds)) goal at \(fast.goalEnd.formatted(date: .omitted, time: .shortened)).")
            }
        }

        let plan = ScheduleStore.load()
        guard plan.isEnabled, plan.remindAtStart else { return }
        for weekday in plan.weekdays {
            let content = UNMutableNotificationContent()
            content.title = "Time to start your fast"
            content.body = "Your \(Format.goal(seconds: plan.goalSeconds)) fast is scheduled to start now."
            content.sound = .default
            content.categoryIdentifier = startCategory
            var when = DateComponents()
            when.weekday = weekday
            when.hour = plan.startHour
            when.minute = plan.startMinute
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
            center.add(UNNotificationRequest(identifier: "fasting.start.\(weekday)", content: content, trigger: trigger))
        }
    }

    private static func schedule(_ id: String, at date: Date, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
