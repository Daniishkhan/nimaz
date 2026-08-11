import Foundation
import XCTest
@testable import NimazCore

final class NimazCoreTests: XCTestCase {
    func testBeforeFajrSelectsFajr() {
        let schedule = makeSchedule()
        let next = ObligatoryPrayerSelector.next(in: schedule, after: date(hour: 4))

        XCTAssertEqual(next, NextPrayer(prayer: .fajr, time: date(hour: 5)))
    }

    func testSunriseIsNeverSelectedAsNextPrayer() {
        let schedule = makeSchedule()
        let next = ObligatoryPrayerSelector.next(in: schedule, after: date(hour: 5, minute: 30))

        XCTAssertEqual(next, NextPrayer(prayer: .dhuhr, time: date(hour: 12)))
    }

    func testImmediatelyBeforeIshaSelectsIsha() throws {
        let schedule = makeSchedule()
        let calculator = RecordingCalculator(schedules: [15: schedule, 16: makeSchedule(day: 16)])
        let service = PrayerScheduleService(calculator: calculator)

        let snapshot = try service.snapshot(
            at: date(hour: 19, minute: 59),
            profile: .firstRunDefault
        )

        XCTAssertEqual(snapshot.next, NextPrayer(prayer: .isha, time: date(hour: 20)))
        XCTAssertEqual(calculator.requestedDays, [15])
    }

    func testAtAndAfterIshaSelectTomorrowFajrUsingIslamabadCalendarDay() throws {
        let today = makeSchedule()
        let tomorrow = makeSchedule(day: 16)
        let calculator = RecordingCalculator(schedules: [15: today, 16: tomorrow])
        let service = PrayerScheduleService(calculator: calculator)

        let exactSnapshot = try service.snapshot(at: date(hour: 20), profile: .firstRunDefault)
        XCTAssertEqual(exactSnapshot.next, NextPrayer(prayer: .fajr, time: date(day: 16, hour: 5)))
        XCTAssertEqual(calculator.requestedDays, [15, 16])

        calculator.requestedDays.removeAll()
        let afterSnapshot = try service.snapshot(at: date(hour: 20, minute: 1), profile: .firstRunDefault)
        XCTAssertEqual(afterSnapshot.next, NextPrayer(prayer: .fajr, time: date(day: 16, hour: 5)))
        XCTAssertEqual(calculator.requestedDays, [15, 16])
    }

    func testCivilDateUsesKarachiWhenMacDateCouldDiffer() {
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let instant = utcCalendar.date(from: DateComponents(year: 2025, month: 1, day: 1, hour: 20, minute: 20))!
        let components = Islamabad.civilDateComponents(for: instant)

        XCTAssertEqual(components.year, 2025)
        XCTAssertEqual(components.month, 1)
        XCTAssertEqual(components.day, 2)
    }

    func testCalculationFailureIsSurfaced() {
        let service = PrayerScheduleService(calculator: FailingCalculator())

        XCTAssertThrowsError(try service.snapshot(at: date(hour: 10), profile: .firstRunDefault)) { error in
            XCTAssertEqual(error as? PrayerCalculationError, .unavailable)
        }
    }

    func testCountdownRoundsUpAndNeverGoesNegative() {
        XCTAssertEqual(CountdownFormatter.string(for: 1), "1m")
        XCTAssertEqual(CountdownFormatter.string(for: 59), "1m")
        XCTAssertEqual(CountdownFormatter.string(for: 60), "1m")
        XCTAssertEqual(CountdownFormatter.string(for: 61), "2m")
        XCTAssertEqual(CountdownFormatter.string(for: -1), "Now")
    }

    func testFixedIslamabadAdhanScheduleFormatsInKarachi() throws {
        let now = date(year: 2025, month: 1, day: 15, hour: 10)
        let snapshot = try PrayerScheduleService().snapshot(at: now, profile: .firstRunDefault)

        XCTAssertEqual(snapshot.today.civilDate.year, 2025)
        XCTAssertEqual(snapshot.today.civilDate.month, 1)
        XCTAssertEqual(snapshot.today.civilDate.day, 15)
        XCTAssertFalse(IslamabadDateFormatter.timeString(for: snapshot.today.fajr).isEmpty)
        XCTAssertGreaterThan(snapshot.today.dhuhr, snapshot.today.fajr)
        XCTAssertGreaterThan(snapshot.today.isha, snapshot.today.maghrib)
    }

    private func makeSchedule(day: Int = 15) -> PrayerSchedule {
        PrayerSchedule(
            civilDate: civilDate(day: day),
            fajr: date(day: day, hour: 5),
            sunrise: date(day: day, hour: 6),
            dhuhr: date(day: day, hour: 12),
            asr: date(day: day, hour: 15),
            maghrib: date(day: day, hour: 18),
            isha: date(day: day, hour: 20)
        )
    }

    private func civilDate(day: Int) -> DateComponents {
        DateComponents(calendar: Islamabad.calendar, timeZone: Islamabad.timeZone, year: 2025, month: 1, day: day)
    }

    private func date(year: Int = 2025, month: Int = 1, day: Int = 15, hour: Int, minute: Int = 0) -> Date {
        Islamabad.calendar.date(from: DateComponents(
            calendar: Islamabad.calendar,
            timeZone: Islamabad.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        ))!
    }
}

private final class RecordingCalculator: PrayerScheduleCalculating {
    let schedules: [Int: PrayerSchedule]
    var requestedDays: [Int] = []

    init(schedules: [Int: PrayerSchedule]) {
        self.schedules = schedules
    }

    func schedule(for civilDate: DateComponents, profile: PrayerProfile) throws -> PrayerSchedule {
        guard let day = civilDate.day, let schedule = schedules[day] else {
            throw PrayerCalculationError.unavailable
        }
        requestedDays.append(day)
        return schedule
    }
}

private struct FailingCalculator: PrayerScheduleCalculating {
    func schedule(for civilDate: DateComponents, profile: PrayerProfile) throws -> PrayerSchedule {
        throw PrayerCalculationError.unavailable
    }
}
