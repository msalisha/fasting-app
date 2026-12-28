import Foundation

// Shared by the iPhone app, the Watch app and the Watch complications.
// The iPhone is the single source of truth: it sends the watch a small snapshot of the state,
// and the watch sends back commands (start, end, change goal) with the time they were tapped.

/// What the watch needs to show. Sent by the phone after every change.
struct WatchState: Codable, Equatable {
    var activeStart: Date?
    var activeGoalSeconds: Double
    var defaultGoalSeconds: Double
    var lastFastEnd: Date?
    var lastFastSeconds: Double?
    var nextScheduledStart: Date?
    /// `AccentTheme` raw value chosen on the phone.
    var accentTheme: String
    /// When this snapshot was made. Older snapshots never replace newer ones.
    var updatedAt: Date
    /// True when new fasts can't be started (trial over and not bought, or trial not started).
    /// Optional so states saved by older versions still decode.
    var isLocked: Bool? = nil

    static let empty = WatchState(
        activeStart: nil,
        activeGoalSeconds: 16 * 3600,
        defaultGoalSeconds: 16 * 3600,
        lastFastEnd: nil,
        lastFastSeconds: nil,
        nextScheduledStart: nil,
        accentTheme: "sage",
        updatedAt: .distantPast)

    var isFasting: Bool { activeStart != nil }

    var goalEnd: Date? { activeStart.map { $0.addingTimeInterval(activeGoalSeconds) } }

    func elapsed(at now: Date) -> TimeInterval {
        guard let activeStart else { return 0 }
        return max(0, now.timeIntervalSince(activeStart))
    }

    func progress(at now: Date) -> Double {
        guard isFasting, activeGoalSeconds > 0 else { return 0 }
        return min(1, elapsed(at: now) / activeGoalSeconds)
    }
}

/// Something the user did on the watch, for the phone to apply.
enum WatchCommand: Codable, Equatable {
    case start(at: Date, goalSeconds: Double)
    case end(at: Date)
    case setGoal(seconds: Double)
}

/// WatchConnectivity dictionaries carry these as JSON data under fixed keys.
enum WatchSync {
    static let stateKey = "state"
    static let commandKey = "command"

    static func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from dictionary: [String: Any], key: String) -> T? {
        guard let data = dictionary[key] as? Data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
