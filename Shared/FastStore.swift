import Foundation
import SwiftData
import WidgetKit
import UserNotifications
import FastingCore

/// Reads and writes fasts in the shared database (see `Persistence`),
/// so the app, the widgets and the Control (lock screen button) all see the same data.
enum FastStore {
    static let widgetKind = "FastingWidget"

    /// Set by the app to hear about every change (it sends the new state to the Apple Watch).
    /// Nil in the widget extension.
    static var onChange: ((FastingData) -> Void)?
    static let controlKind = "FastingControl"

    private static let goalKey = "defaultGoalSeconds"

    /// Goal given to the next fast that is started. Stored per device in the App Group.
    private static var defaultGoalSeconds: TimeInterval {
        get {
            let stored = AppGroup.defaults.double(forKey: goalKey)
            return stored > 0 ? stored : FastingData.defaultGoalSeconds
        }
        set { AppGroup.defaults.set(newValue, forKey: goalKey) }
    }

    static func load() -> FastingData {
        let context = ModelContext(Persistence.container)
        return snapshot(of: fetchRecords(in: context))
    }

    /// Load, change, save, and refresh every surface that shows fasting state.
    @discardableResult
    static func mutate(_ change: (inout FastingData) -> Void) -> FastingData {
        let context = ModelContext(Persistence.container)
        let records = fetchRecords(in: context)

        var data = snapshot(of: records)
        change(&data)
        data = data.resolvingDuplicates()

        // Make the stored records match `data`: update or insert what is in it, delete what is not.
        var wanted: [UUID: Fast] = [:]
        for fast in data.fasts { wanted[fast.id] = fast }
        for record in records {
            if let fast = wanted.removeValue(forKey: record.uuid) {
                if record.fast != fast { record.update(from: fast) }
            } else {
                context.delete(record)
            }
        }
        for fast in wanted.values {
            context.insert(FastRecord(fast))
        }
        try? context.save()
        defaultGoalSeconds = data.goalSeconds

        refreshSurfaces(with: data)
        return data
    }

    /// Reloads widgets and the control, and reschedules the goal notification.
    /// Safe to call from any thread: anything that needs the main thread moves there itself.
    static func refreshSurfaces(with data: FastingData) {
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadControls(ofKind: controlKind)
        Reminders.sync(with: data)
        LiveActivityController.sync(with: data)
        onChange?(data)
    }

    private static func fetchRecords(in context: ModelContext) -> [FastRecord] {
        (try? context.fetch(FetchDescriptor<FastRecord>())) ?? []
    }

    private static func snapshot(of records: [FastRecord]) -> FastingData {
        FastingData(fasts: records.map(\.fast), goalSeconds: defaultGoalSeconds).resolvingDuplicates()
    }

    /// Starts a fast unless one is already running. Returns true if a fast was started.
    @discardableResult
    static func startFast(at date: Date = .now, goalSeconds: TimeInterval? = nil) -> Bool {
        // After the free trial, new fasts need the one-time purchase. This covers every way in:
        // the app, widgets, the Lock Screen control, Siri, reminders and the watch.
        guard AccessCache.canStartFasts else { return false }
        var started = false
        mutate { data in
            guard data.activeFast == nil else { return }
            data.fasts.append(Fast(start: date, goalSeconds: goalSeconds ?? data.goalSeconds))
            started = true
        }
        return started
    }

    /// Ends the running fast. Returns the finished fast, or nil if none was running.
    @discardableResult
    static func endFast(at date: Date = .now) -> Fast? {
        var finished: Fast?
        mutate { data in
            guard let i = data.fasts.firstIndex(where: \.isActive) else { return }
            data.fasts[i].end = Date.later(date, data.fasts[i].start)
            finished = data.fasts[i]
        }
        return finished
    }
}
