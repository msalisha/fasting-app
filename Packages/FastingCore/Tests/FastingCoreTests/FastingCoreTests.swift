import XCTest
@testable import FastingCore

final class FastTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testActiveFastProgressAndGoal() {
        let fast = Fast(start: t0, goalHours: 16)
        XCTAssertTrue(fast.isActive)
        XCTAssertEqual(fast.progress(at: t0.addingTimeInterval(8 * 3600)), 0.5, accuracy: 0.0001)
        XCTAssertFalse(fast.metGoal(at: t0.addingTimeInterval(15.9 * 3600)))
        XCTAssertTrue(fast.metGoal(at: t0.addingTimeInterval(16 * 3600)))
        XCTAssertEqual(fast.progress(at: t0.addingTimeInterval(40 * 3600)), 1)
        XCTAssertEqual(fast.goalEnd, t0.addingTimeInterval(16 * 3600))
    }

    func testCompletedFastIgnoresNow() {
        let fast = Fast(start: t0, end: t0.addingTimeInterval(3600), goalHours: 16)
        XCTAssertFalse(fast.isActive)
        XCTAssertEqual(fast.duration(at: t0.addingTimeInterval(99 * 3600)), 3600)
    }

    func testDurationNeverNegative() {
        let fast = Fast(start: t0, goalHours: 16)
        XCTAssertEqual(fast.duration(at: t0.addingTimeInterval(-500)), 0)
    }

    func testFastingDataOrdering() {
        let old = Fast(start: t0, end: t0.addingTimeInterval(3600), goalHours: 16)
        let new = Fast(start: t0.addingTimeInterval(86_400), end: t0.addingTimeInterval(90_000), goalHours: 16)
        let active = Fast(start: t0.addingTimeInterval(200_000), goalHours: 16)
        let data = FastingData(fasts: [old, active, new])
        XCTAssertEqual(data.activeFast, active)
        XCTAssertEqual(data.completedFasts, [new, old])
        XCTAssertEqual(data.lastCompletedFast, new)
    }

    func testGoalSecondsAndHoursAgree() {
        var fast = Fast(start: t0, goalSeconds: 30 * 60)
        XCTAssertEqual(fast.goalHours, 0.5, accuracy: 0.0001)
        XCTAssertEqual(fast.goalEnd, t0.addingTimeInterval(1800))
        XCTAssertTrue(fast.metGoal(at: t0.addingTimeInterval(1800)))
        fast.goalHours = 18
        XCTAssertEqual(fast.goalSeconds, 18 * 3600, accuracy: 0.0001)
        XCTAssertEqual(Fast(start: t0, goalHours: 16).goalSeconds, 57_600, accuracy: 0.0001)
        XCTAssertEqual(FastingData().goalSeconds, 57_600, accuracy: 0.0001)
    }

    func testDuplicateRunningFastsKeepTheEarliest() {
        let done = Fast(start: t0, end: t0.addingTimeInterval(3600), goalHours: 16)
        let first = Fast(start: t0.addingTimeInterval(10_000), goalHours: 16)
        let second = Fast(start: t0.addingTimeInterval(10_300), goalHours: 16)
        let data = FastingData(fasts: [second, done, first])
        XCTAssertEqual(data.duplicateActiveFastIDs, [second.id])
        let resolved = data.resolvingDuplicates()
        XCTAssertEqual(resolved.fasts, [first, done])
        XCTAssertEqual(resolved.activeFast, first)
    }

    func testNoDuplicatesLeavesDataAlone() {
        let done = Fast(start: t0, end: t0.addingTimeInterval(3600), goalHours: 16)
        let active = Fast(start: t0.addingTimeInterval(10_000), goalHours: 16)
        let data = FastingData(fasts: [done, active])
        XCTAssertTrue(data.duplicateActiveFastIDs.isEmpty)
        XCTAssertEqual(data.resolvingDuplicates().fasts, [active, done])
    }

    func testCodableRoundTrip() throws {
        let data = FastingData(fasts: [Fast(start: t0, end: t0.addingTimeInterval(60), goalHours: 18)], goalSeconds: 18 * 3600)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(FastingData.self, from: encoder.encode(data))
        XCTAssertEqual(decoded.fasts, data.fasts)
        XCTAssertEqual(decoded.goalHours, 18)
    }
}

final class FormatTests: XCTestCase {
    func testHoursMinutes() {
        XCTAssertEqual(Format.hoursMinutes(0), "0h 00m")
        XCTAssertEqual(Format.hoursMinutes(16 * 3600 + 5 * 60 + 59), "16h 05m")
        XCTAssertEqual(Format.hoursMinutes(-10), "0h 00m")
    }

    func testClock() {
        XCTAssertEqual(Format.clock(16 * 3600 + 5 * 60 + 32), "16:05:32")
        XCTAssertEqual(Format.clock(59), "0:00:59")
    }

    func testGoal() {
        XCTAssertEqual(Format.goal(16), "16h")
        XCTAssertEqual(Format.goal(16.5), "16h 30m")
        XCTAssertEqual(Format.goal(seconds: 45 * 60), "45m")
        XCTAssertEqual(Format.goal(seconds: 72 * 3600), "72h")
        XCTAssertEqual(Format.goal(seconds: 16 * 3600 + 20 * 60), "16h 20m")
    }
}

final class DateCompareTests: XCTestCase {
    private let a = Date(timeIntervalSinceReferenceDate: 100)
    private let b = Date(timeIntervalSinceReferenceDate: 200)

    func testComparisons() {
        XCTAssertTrue(a.isBefore(b))
        XCTAssertTrue(b.isAfter(a))
        XCTAssertTrue(a.isOnOrBefore(a))
        XCTAssertFalse(b.isOnOrBefore(a))
        XCTAssertEqual(Date.earlier(a, b), a)
        XCTAssertEqual(Date.later(a, b), b)
    }

    func testSpanIsOrderedEitherWay() {
        XCTAssertEqual(Date.span(b, a).lowerBound, a)
        XCTAssertEqual(Date.span(b, a).upperBound, b)
    }
}

final class StatsTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func fast(daysAgo: Double, hours: Double, goal: Double = 16) -> Fast {
        let start = t0.addingTimeInterval(-daysAgo * 86_400)
        return Fast(start: start, end: start.addingTimeInterval(hours * 3600), goalHours: goal)
    }

    func testEmpty() {
        let stats = FastingStats(fasts: [])
        XCTAssertEqual(stats.count, 0)
        XCTAssertEqual(stats.average, 0)
        XCTAssertEqual(stats.longest, 0)
        XCTAssertEqual(stats.goalHitRate, 0)
        XCTAssertEqual(stats.streak, 0)
    }

    func testStatsNewestFirst() {
        // Newest first: two that met the goal, then a miss, then another hit.
        let fasts = [fast(daysAgo: 1, hours: 16), fast(daysAgo: 2, hours: 18), fast(daysAgo: 3, hours: 10), fast(daysAgo: 4, hours: 20)]
        let stats = FastingStats(fasts: fasts)
        XCTAssertEqual(stats.count, 4)
        XCTAssertEqual(stats.average, 16 * 3600, accuracy: 0.001)
        XCTAssertEqual(stats.longest, 20 * 3600, accuracy: 0.001)
        XCTAssertEqual(stats.goalHitRate, 0.75, accuracy: 0.0001)
        XCTAssertEqual(stats.streak, 2)
    }
}

final class DaySegmentTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    func testFastAcrossMidnightSplitsIntoTwoDays() {
        let fast = Fast(start: date(10, 20), end: date(11, 12), goalHours: 16)
        let segments = DaySegment.make(from: [fast], days: 14, now: date(12, 9), calendar: calendar)
        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].day, date(10, 0))
        XCTAssertEqual(segments[0].startHour, 20, accuracy: 0.0001)
        XCTAssertEqual(segments[0].endHour, 24, accuracy: 0.0001)
        XCTAssertEqual(segments[1].day, date(11, 0))
        XCTAssertEqual(segments[1].startHour, 0, accuracy: 0.0001)
        XCTAssertEqual(segments[1].endHour, 12, accuracy: 0.0001)
        XCTAssertTrue(segments.allSatisfy { $0.metGoal && !$0.isActive })
    }

    func testActiveFastRunsUntilNow() {
        let fast = Fast(start: date(12, 6), goalHours: 16)
        let segments = DaySegment.make(from: [fast], days: 14, now: date(12, 9), calendar: calendar)
        XCTAssertEqual(segments.count, 1)
        XCTAssertEqual(segments[0].endHour, 9, accuracy: 0.0001)
        XCTAssertTrue(segments[0].isActive)
        XCTAssertFalse(segments[0].metGoal)
    }

    func testFastsOutsideWindowAreClippedOrDropped() {
        let old = Fast(start: date(1, 8), end: date(1, 20), goalHours: 12)
        let straddling = Fast(start: date(9, 18), end: date(10, 6), goalHours: 12)
        // 3-day window ending on the 12th starts at midnight on the 10th.
        let segments = DaySegment.make(from: [old, straddling], days: 3, now: date(12, 9), calendar: calendar)
        XCTAssertEqual(segments.count, 1)
        XCTAssertEqual(segments[0].day, date(10, 0))
        XCTAssertEqual(segments[0].startHour, 0, accuracy: 0.0001)
        XCTAssertEqual(segments[0].endHour, 6, accuracy: 0.0001)
    }

    func testDaysListNewestFirst() {
        let days = DaySegment.days(3, now: date(12, 9), calendar: calendar)
        XCTAssertEqual(days, [date(12, 0), date(11, 0), date(10, 0)])
    }
}

final class PresetTests: XCTestCase {
    func testPresetsAreOrderedAndUnique() {
        let hours = FastingPreset.all.map(\.hours)
        XCTAssertEqual(hours, [12, 14, 16, 18, 20, 24, 36])
        XCTAssertEqual(FastingPreset.all[2].title, "16h")
        XCTAssertEqual(FastingPreset.all[2].seconds, 57_600)
    }

    func testMatching() {
        XCTAssertEqual(FastingPreset.matching(seconds: 16 * 3600)?.hours, 16)
        XCTAssertNil(FastingPreset.matching(seconds: 16.5 * 3600))
    }

    func testCustomClampRoundsAndLimits() {
        XCTAssertEqual(CustomDuration.clamp(0), 30 * 60)
        XCTAssertEqual(CustomDuration.clamp(16 * 3600 + 32 * 60), 16 * 3600 + 30 * 60)
        XCTAssertEqual(CustomDuration.clamp(16 * 3600 + 33 * 60), 16 * 3600 + 35 * 60)
        XCTAssertEqual(CustomDuration.clamp(999 * 3600), 168 * 3600)
    }

    func testSplitAndCombine() {
        let parts = CustomDuration.split(16 * 3600 + 30 * 60)
        XCTAssertEqual(parts.hours, 16)
        XCTAssertEqual(parts.minutes, 30)
        XCTAssertEqual(CustomDuration.combine(hours: 16, minutes: 30), 59_400)
        XCTAssertEqual(CustomDuration.combine(hours: 0, minutes: 0), 1800)
        XCTAssertEqual(CustomDuration.combine(hours: 168, minutes: 55), 168 * 3600)
    }
}

final class StageTests: XCTestCase {
    func testStagesStartAtZeroAndIncrease() {
        let starts = FastingStage.all.map(\.startHour)
        XCTAssertEqual(starts.first, 0)
        XCTAssertEqual(starts, starts.sorted())
        XCTAssertEqual(Set(FastingStage.all.map(\.id)).count, FastingStage.all.count)
    }

    func testStageLookup() {
        XCTAssertEqual(FastingStage.stage(atElapsed: -5).name, "Fed")
        XCTAssertEqual(FastingStage.stage(atElapsed: 0).name, "Fed")
        XCTAssertEqual(FastingStage.stage(atElapsed: 4 * 3600 - 1).name, "Fed")
        XCTAssertEqual(FastingStage.stage(atElapsed: 4 * 3600).name, "Settling")
        XCTAssertEqual(FastingStage.stage(atElapsed: 19 * 3600).name, "Fat burning")
        XCTAssertEqual(FastingStage.stage(atElapsed: 100 * 3600).name, "Extended fast")
    }

    func testNextStage() {
        XCTAssertEqual(FastingStage.next(afterElapsed: 0)?.name, "Settling")
        XCTAssertEqual(FastingStage.next(afterElapsed: 12 * 3600)?.name, "Fat burning")
        XCTAssertNil(FastingStage.next(afterElapsed: 48 * 3600))
    }
}

final class ScheduleTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "en_US_POSIX")
        c.firstWeekday = 2
        return c
    }()

    /// 2026-11-30 is a Monday.
    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    func testLaterTodayWhenBeforeStartTime() {
        let schedule = FastingSchedule(isEnabled: true, startHour: 20)
        XCTAssertEqual(schedule.nextStart(after: date(30, 9), calendar: calendar), date(30, 20))
    }

    func testTomorrowWhenStartTimePassed() {
        let schedule = FastingSchedule(isEnabled: true, startHour: 20)
        XCTAssertEqual(schedule.nextStart(after: date(30, 20), calendar: calendar), date(30, 20).addingTimeInterval(86_400))
    }

    func testSkipsDaysNotChosenAndWrapsTheWeek() {
        // Monday only; asking after Monday's start gives next Monday (Dec 7).
        let schedule = FastingSchedule(isEnabled: true, weekdays: [2], startHour: 20, startMinute: 30)
        let next = schedule.nextStart(after: date(30, 21), calendar: calendar)
        XCTAssertEqual(next, date(30, 20, 30).addingTimeInterval(7 * 86_400))
    }

    func testWeekdaysOnlySkipsTheWeekend() {
        let schedule = FastingSchedule(isEnabled: true, weekdays: [2, 3, 4, 5, 6], startHour: 19)
        // Friday Dec 4 after 19:00 → Monday Dec 7.
        let friday = date(30, 21).addingTimeInterval(4 * 86_400)
        let next = schedule.nextStart(after: friday, calendar: calendar)
        XCTAssertEqual(next, date(30, 19).addingTimeInterval(7 * 86_400))
    }

    func testNoDaysMeansNoStart() {
        let schedule = FastingSchedule(isEnabled: true, weekdays: [])
        XCTAssertNil(schedule.nextStart(after: date(30, 9), calendar: calendar))
        XCTAssertTrue(schedule.upcomingStarts(after: date(30, 9), count: 3, calendar: calendar).isEmpty)
    }

    func testUpcomingStartsAreInOrder() {
        let schedule = FastingSchedule(isEnabled: true, weekdays: [2, 4], startHour: 8)
        let starts = schedule.upcomingStarts(after: date(30, 9), count: 3, calendar: calendar)
        XCTAssertEqual(starts, [
            date(30, 8).addingTimeInterval(2 * 86_400),   // Wed Dec 2
            date(30, 8).addingTimeInterval(7 * 86_400),   // Mon Dec 7
            date(30, 8).addingTimeInterval(9 * 86_400),   // Wed Dec 9
        ])
    }

    func testDaylightSavingDayStillFindsAStart() {
        var london = Calendar(identifier: .gregorian)
        london.timeZone = TimeZone(identifier: "Europe/London")!
        // Clocks go forward at 01:00 on Sunday 29 March 2026, so 01:30 doesn't exist that day.
        let schedule = FastingSchedule(isEnabled: true, weekdays: [1], startHour: 1, startMinute: 30)
        let saturday = london.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 12))!
        let next = schedule.nextStart(after: saturday, calendar: london)
        XCTAssertNotNil(next)
        XCTAssertTrue(next!.isAfter(saturday))
        XCTAssertTrue(next!.isBefore(saturday.addingTimeInterval(2 * 86_400)))
    }

    func testInitClampsValues() {
        let schedule = FastingSchedule(weekdays: [0, 3, 9], startHour: 30, startMinute: -5)
        XCTAssertEqual(schedule.weekdays, [3])
        XCTAssertEqual(schedule.startHour, 23)
        XCTAssertEqual(schedule.startMinute, 0)
    }

    func testDaysSummary() {
        XCTAssertEqual(FastingSchedule().daysSummary(calendar: calendar), "Every day")
        XCTAssertEqual(FastingSchedule(weekdays: [2, 3, 4, 5, 6]).daysSummary(calendar: calendar), "Weekdays")
        XCTAssertEqual(FastingSchedule(weekdays: [1, 7]).daysSummary(calendar: calendar), "Weekends")
        XCTAssertEqual(FastingSchedule(weekdays: [1, 2, 6]).daysSummary(calendar: calendar), "Mon, Fri, Sun")
    }

    func testOrderedWeekdaysFollowFirstWeekday() {
        XCTAssertEqual(FastingSchedule.orderedWeekdays(calendar: calendar), [2, 3, 4, 5, 6, 7, 1])
    }

    func testReminderStartsCoverTheWindow() {
        let schedule = FastingSchedule(isEnabled: true, startHour: 20)
        let starts = schedule.reminderStarts(after: date(30, 9), within: 3, skippingUntil: nil, calendar: calendar)
        // Mon 20:00, Tue 20:00, Wed 20:00 (Thu 09:00 is the end of the window).
        XCTAssertEqual(starts, [date(30, 20),
                                date(30, 20).addingTimeInterval(86_400),
                                date(30, 20).addingTimeInterval(2 * 86_400)])
    }

    func testReminderStartsSkipWhileFasting() {
        let schedule = FastingSchedule(isEnabled: true, startHour: 20)
        // A fast that runs until Tuesday noon: Monday 20:00 is skipped, Tuesday 20:00 is kept.
        let busyUntil = date(30, 12).addingTimeInterval(86_400)
        let starts = schedule.reminderStarts(after: date(30, 9), within: 2, skippingUntil: busyUntil, calendar: calendar)
        XCTAssertEqual(starts, [date(30, 20).addingTimeInterval(86_400)])
    }

    func testReminderStartsEmptyCases() {
        XCTAssertTrue(FastingSchedule(isEnabled: true, weekdays: []).reminderStarts(
            after: date(30, 9), within: 14, skippingUntil: nil, calendar: calendar).isEmpty)
        XCTAssertTrue(FastingSchedule(isEnabled: true).reminderStarts(
            after: date(30, 9), within: 0, skippingUntil: nil, calendar: calendar).isEmpty)
    }

    func testReminderStartsAtMostOnePerDay() {
        let schedule = FastingSchedule(isEnabled: true, startHour: 7)
        let starts = schedule.reminderStarts(after: date(30, 6), within: 14, skippingUntil: nil, calendar: calendar)
        XCTAssertEqual(starts.count, 14)
    }

    func testCodableRoundTrip() throws {
        let schedule = FastingSchedule(isEnabled: true, weekdays: [2, 4], startHour: 19, startMinute: 45, goalSeconds: 18 * 3600)
        let decoded = try JSONDecoder().decode(FastingSchedule.self, from: JSONEncoder().encode(schedule))
        XCTAssertEqual(decoded, schedule)
    }
}
