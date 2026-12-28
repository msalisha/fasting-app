import Foundation

/// The numbers on the History screen's insight cards.
public struct FastingInsights: Sendable {
    /// Consecutive most recent completed fasts that met their goal.
    public let streak: Int
    /// When the oldest fast in the current streak started; nil without a streak.
    public let streakStart: Date?
    /// Average length of completed fasts that started in the window.
    public let average: TimeInterval
    /// Share (0...1) of completed fasts in the window that met their goal.
    public let consistency: Double
    /// Completed fasts that started in the window.
    public let windowCount: Int
    /// The longest completed fast ever.
    public let longest: Fast?
    /// Completed fasts that started this calendar week.
    public let fastsThisWeek: Int

    public init(fasts: [Fast], now: Date = Date(), windowDays: Int = 28, calendar: Calendar = .current) {
        let completed = fasts.filter { !$0.isActive }.sorted { $0.start.isAfter($1.start) }

        let streakFasts = completed.prefix { $0.metGoal() }
        streak = streakFasts.count
        streakStart = streakFasts.last?.start

        let cutoff = calendar.date(byAdding: .day, value: -windowDays, to: now) ?? now
        let window = completed.filter { !$0.start.isBefore(cutoff) }
        windowCount = window.count
        average = window.isEmpty ? 0 : window.map { $0.duration() }.reduce(0, +) / Double(window.count)
        consistency = window.isEmpty ? 0 : Double(window.filter { $0.metGoal() }.count) / Double(window.count)

        longest = completed.max { $0.duration() < $1.duration() }

        if let week = calendar.dateInterval(of: .weekOfYear, for: now) {
            fastsThisWeek = completed.filter { !$0.start.isBefore(week.start) }.count
        } else {
            fastsThisWeek = 0
        }
    }
}

/// Hours fasted on each calendar day, for the month calendar.
public enum DailyHours {
    /// Keyed by the start of each day in the month of `month`. A fast across midnight counts
    /// toward both days; a running fast counts up to `now`. Days with no fasting are left out.
    public static func hours(inMonthOf month: Date, fasts: [Fast], now: Date = Date(),
                             calendar: Calendar = .current) -> [Date: Double] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [:] }
        var result: [Date: Double] = [:]
        for fast in fasts {
            let fastEnd = Date.earlier(fast.end ?? now, now)
            var cursor = Date.later(fast.start, interval.start)
            let stop = Date.earlier(fastEnd, interval.end)
            while cursor.isBefore(stop) {
                let dayStart = calendar.startOfDay(for: cursor)
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else { break }
                let segmentEnd = Date.earlier(stop, nextDay)
                result[dayStart, default: 0] += segmentEnd.timeIntervalSince(cursor) / 3600
                cursor = segmentEnd
            }
        }
        return result
    }
}

/// The layout of one month for a calendar grid.
public struct MonthGrid: Sendable, Equatable {
    public let monthStart: Date
    /// Empty cells before the 1st, so it lands under the right weekday.
    public let leadingBlanks: Int
    /// The start of each day in the month.
    public let days: [Date]

    public static func make(for month: Date, calendar: Calendar = .current) -> MonthGrid? {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count
        else { return nil }
        let weekday = calendar.component(.weekday, from: interval.start)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7
        let days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
        return MonthGrid(monthStart: interval.start, leadingBlanks: blanks, days: days)
    }
}

/// Fasts grouped by the calendar week they started in, newest week first.
public struct FastWeek: Identifiable, Sendable {
    public let weekStart: Date
    public let fasts: [Fast]
    public var id: Date { weekStart }

    public static func group(_ fasts: [Fast], calendar: Calendar = .current) -> [FastWeek] {
        var byWeek: [Date: [Fast]] = [:]
        for fast in fasts {
            let start = calendar.dateInterval(of: .weekOfYear, for: fast.start)?.start ?? calendar.startOfDay(for: fast.start)
            byWeek[start, default: []].append(fast)
        }
        return byWeek
            .map { FastWeek(weekStart: $0.key, fasts: $0.value.sorted { $0.start.isAfter($1.start) }) }
            .sorted { $0.weekStart.isAfter($1.weekStart) }
    }
}
