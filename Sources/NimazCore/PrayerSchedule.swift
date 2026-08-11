import Foundation

public enum ObligatoryPrayer: String, CaseIterable, Identifiable, Sendable {
    case fajr
    case dhuhr
    case asr
    case maghrib
    case isha

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fajr: "Fajr"
        case .dhuhr: "Dhuhr"
        case .asr: "Asr"
        case .maghrib: "Maghrib"
        case .isha: "Isha"
        }
    }
}

public struct PrayerSchedule: Equatable, Sendable {
    public let civilDate: DateComponents
    public let fajr: Date
    public let sunrise: Date
    public let dhuhr: Date
    public let asr: Date
    public let maghrib: Date
    public let isha: Date

    public init(
        civilDate: DateComponents,
        fajr: Date,
        sunrise: Date,
        dhuhr: Date,
        asr: Date,
        maghrib: Date,
        isha: Date
    ) {
        self.civilDate = civilDate
        self.fajr = fajr
        self.sunrise = sunrise
        self.dhuhr = dhuhr
        self.asr = asr
        self.maghrib = maghrib
        self.isha = isha
    }

    public func time(for prayer: ObligatoryPrayer) -> Date {
        switch prayer {
        case .fajr: fajr
        case .dhuhr: dhuhr
        case .asr: asr
        case .maghrib: maghrib
        case .isha: isha
        }
    }

    public var obligatoryTimes: [(prayer: ObligatoryPrayer, time: Date)] {
        ObligatoryPrayer.allCases.map { ($0, time(for: $0)) }
    }
}

public struct NextPrayer: Equatable, Sendable {
    public let prayer: ObligatoryPrayer
    public let time: Date

    public init(prayer: ObligatoryPrayer, time: Date) {
        self.prayer = prayer
        self.time = time
    }
}

public struct ScheduleSnapshot: Equatable, Sendable {
    public let today: PrayerSchedule
    public let next: NextPrayer

    public init(today: PrayerSchedule, next: NextPrayer) {
        self.today = today
        self.next = next
    }
}

public enum PrayerCalculationError: LocalizedError, Equatable, Sendable {
    case unavailable
    case invalidCivilDate
    case underlying(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable:
            "Prayer times could not be calculated for this date."
        case .invalidCivilDate:
            "The Islamabad calendar date is invalid."
        case let .underlying(message):
            message
        }
    }
}
