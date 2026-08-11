import Adhan
import Foundation

public protocol PrayerScheduleCalculating {
    func schedule(for civilDate: DateComponents, profile: PrayerProfile) throws -> PrayerSchedule
}

public struct AdhanPrayerScheduleCalculator: PrayerScheduleCalculating {
    public init() {}

    public func schedule(for civilDate: DateComponents, profile: PrayerProfile) throws -> PrayerSchedule {
        var parameters = profile.calculationMethod.adhanMethod.params
        parameters.madhab = profile.asrMadhab.adhanMadhab

        guard let times = PrayerTimes(
            coordinates: Coordinates(latitude: Islamabad.latitude, longitude: Islamabad.longitude),
            date: civilDate,
            calculationParameters: parameters
        ) else {
            throw PrayerCalculationError.unavailable
        }

        return PrayerSchedule(
            civilDate: civilDate,
            fajr: times.fajr,
            sunrise: times.sunrise,
            dhuhr: times.dhuhr,
            asr: times.asr,
            maghrib: times.maghrib,
            isha: times.isha
        )
    }
}

public enum ObligatoryPrayerSelector {
    /// Selects a strictly future obligatory prayer. Sunrise is intentionally not an eligible result.
    public static func next(in schedule: PrayerSchedule, after now: Date) -> NextPrayer? {
        for entry in schedule.obligatoryTimes where entry.time > now {
            return NextPrayer(prayer: entry.prayer, time: entry.time)
        }
        return nil
    }
}

public struct PrayerScheduleService {
    private let calculator: any PrayerScheduleCalculating

    public init(calculator: any PrayerScheduleCalculating = AdhanPrayerScheduleCalculator()) {
        self.calculator = calculator
    }

    /// Builds today's Islamabad schedule and, after Isha, derives tomorrow with the Islamabad calendar.
    public func snapshot(at now: Date, profile: PrayerProfile) throws -> ScheduleSnapshot {
        let todayDate = Islamabad.civilDateComponents(for: now)
        let today = try calculator.schedule(for: todayDate, profile: profile)

        if let next = ObligatoryPrayerSelector.next(in: today, after: now) {
            return ScheduleSnapshot(today: today, next: next)
        }

        guard let todayMidnight = Islamabad.calendar.date(from: todayDate),
              let tomorrowMidnight = Islamabad.calendar.date(byAdding: .day, value: 1, to: todayMidnight)
        else {
            throw PrayerCalculationError.invalidCivilDate
        }

        let tomorrowDate = Islamabad.civilDateComponents(for: tomorrowMidnight)
        let tomorrow = try calculator.schedule(for: tomorrowDate, profile: profile)
        return ScheduleSnapshot(
            today: today,
            next: NextPrayer(prayer: .fajr, time: tomorrow.fajr)
        )
    }
}
