import Foundation

/// A repeating fasting plan, e.g. "16h fasts starting at 8 PM on weekdays".
public struct FastingSchedule: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    /// Calendar weekdays: 1 = Sunday … 7 = Saturday.
    public var weekdays: Set<Int>
    public var startHour: Int
    public var startMinute: Int
    public var goalSeconds: TimeInterval
    /// Send a "time to start" reminder at the start time.
    public var remindAtStart: Bool

    public init(isEnabled: Bool = false,
                weekdays: Set<Int> = Set(1...7),
                startHour: Int = 20,
                startMinute: Int = 0,
                goalSeconds: TimeInterval = FastingData.defaultGoalSeconds,
                remindAtStart: Bool = true) {
        self.isEnabled = isEnabled
        self.weekdays = weekdays.filter { (1...7).contains($0) }
        self.startHour = min(23, max(0, startHour))
        self.startMinute = min(59, max(0, startMinute))
        self.goalSeconds = goalSeconds
        self.remindAtStart = remindAtStart
    }

    /// The first scheduled start strictly after `date`, or nil if no days are chosen.
    public func nextStart(after date: Date, calendar: Calendar = .current) -> Date? {
        guard !weekdays.isEmpty else { return nil }
        let today = calendar.startOfDay(for: date)
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  weekdays.contains(calendar.component(.weekday, from: day)),
                  let start = calendar.date(bySettingHour: startHour, minute: startMinute, second: 0, of: day)
            else { continue }
            if start.isAfter(date) { return start }
        }
        return nil
    }

    /// The next `count` scheduled starts after `date`, in order.
    public func upcomingStarts(after date: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        var result: [Date] = []
        var cursor = date
        while result.count < count, let next = nextStart(after: cursor, calendar: calendar) {
            result.append(next)
            cursor = next
        }
        return result
    }

    /// Scheduled starts to send a reminder for: those within `days` days after `date`, leaving out
    /// any before `busyUntil` (the running fast's goal time), so nobody is told to start a fast
    /// they are already in.
    public func reminderStarts(after date: Date, within days: Int, skippingUntil busyUntil: Date?,
                               calendar: Calendar = .current) -> [Date] {
        guard days > 0, let limit = calendar.date(byAdding: .day, value: days, to: date) else { return [] }
        // At most one start per day, so days + 1 covers the whole window.
        return upcomingStarts(after: date, count: days + 1, calendar: calendar).filter { start in
            guard start.isOnOrBefore(limit) else { return false }
            if let busyUntil, start.isBefore(busyUntil) { return false }
            return true
        }
    }

    /// Weekdays in display order, starting from the calendar's first day of the week.
    public static func orderedWeekdays(calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// "Every day", "Weekdays", "Weekends" or e.g. "Mon, Wed, Fri".
    public func daysSummary(calendar: Calendar = .current) -> String {
        switch weekdays {
        case Set(1...7): return "Every day"
        case [2, 3, 4, 5, 6]: return "Weekdays"
        case [1, 7]: return "Weekends"
        case []: return "No days"
        default:
            return Self.orderedWeekdays(calendar: calendar)
                .filter(weekdays.contains)
                .map { calendar.shortWeekdaySymbols[$0 - 1] }
                .joined(separator: ", ")
        }
    }
}
