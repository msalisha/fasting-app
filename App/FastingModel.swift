import Foundation
import CoreData
import Observation
import FastingCore

@Observable
@MainActor
final class FastingModel {
    private(set) var data: FastingData = FastStore.load()
    private(set) var schedule: FastingSchedule = ScheduleStore.load()

    var activeFast: Fast? { data.activeFast }
    var completedFasts: [Fast] { data.completedFasts }
    var goalSeconds: TimeInterval { data.goalSeconds }

    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default

        // The fasting schedule changed on another device.
        observers.append(center.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                            object: NSUbiquitousKeyValueStore.default, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, ScheduleStore.pullFromCloud() else { return }
                self.schedule = ScheduleStore.load()
                Reminders.sync(with: self.data)
            }
        })
        NSUbiquitousKeyValueStore.default.synchronize()
        if ScheduleStore.pullFromCloud() {
            schedule = ScheduleStore.load()
        }

        // Another process (the widget or control) or iCloud changed the database.
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        })

        // iCloud finished downloading changes from another device: the widgets need to hear about it too.
        observers.append(center.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event,
                  event.type == .import, event.endDate != nil, event.succeeded
            else { return }
            Task { @MainActor in
                guard let self else { return }
                self.reload()
                FastStore.refreshSurfaces(with: self.data)
            }
        })
    }

    func reload() {
        data = FastStore.load()
        schedule = ScheduleStore.load()
        // Covers fasts started elsewhere (another device, or while the app was closed).
        LiveActivityController.sync(with: data)
        PhoneSession.shared.push(data)
    }

    func start(at date: Date = .now) {
        Reminders.requestPermission()
        FastStore.startFast(at: date)
        reload()
    }

    /// Ends the running fast and returns it, so the caller can offer Undo.
    @discardableResult
    func end(at date: Date = .now) -> Fast? {
        let finished = FastStore.endFast(at: date)
        reload()
        return finished
    }

    /// Undo for "End fast": the fast carries on as if it had never ended.
    func reopen(_ fast: Fast) {
        var reopened = fast
        reopened.end = nil
        save(reopened)
    }

    /// Moves the start of the running fast (never into the future).
    func updateStart(_ date: Date) {
        data = FastStore.mutate { data in
            guard let i = data.fasts.firstIndex(where: \.isActive) else { return }
            data.fasts[i].start = Date.earlier(date, .now)
        }
    }

    /// Changes the default goal, and the running fast's goal too.
    func setGoal(seconds: TimeInterval) {
        data = FastStore.mutate { data in
            data.goalSeconds = seconds
            if let i = data.fasts.firstIndex(where: \.isActive) {
                data.fasts[i].goalSeconds = seconds
            }
        }
    }

    /// Insert or replace a fast (used by the editor and "add past fast").
    func save(_ fast: Fast) {
        data = FastStore.mutate { data in
            if let i = data.fasts.firstIndex(where: { $0.id == fast.id }) {
                data.fasts[i] = fast
            } else {
                data.fasts.append(fast)
            }
        }
    }

    func saveSchedule(_ newValue: FastingSchedule) {
        schedule = newValue
        ScheduleStore.save(newValue)
        Reminders.sync(with: data)
        PhoneSession.shared.push(data)
    }

    func delete(_ fast: Fast) {
        data = FastStore.mutate { data in
            data.fasts.removeAll { $0.id == fast.id }
        }
    }
}
