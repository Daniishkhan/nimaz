import Adhan
import Foundation

public enum CalculationMethodChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case muslimWorldLeague
    case egyptian
    case karachi
    case ummAlQura
    case dubai
    case moonsightingCommittee
    case northAmerica
    case kuwait
    case qatar
    case singapore
    case tehran
    case turkey

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .muslimWorldLeague:
            "Muslim World League"
        case .egyptian:
            "Egyptian General Authority of Survey"
        case .karachi:
            "University of Islamic Sciences, Karachi"
        case .ummAlQura:
            "Umm al-Qura University, Makkah"
        case .dubai:
            "Dubai"
        case .moonsightingCommittee:
            "Moonsighting Committee"
        case .northAmerica:
            "Islamic Society of North America"
        case .kuwait:
            "Kuwait"
        case .qatar:
            "Qatar"
        case .singapore:
            "Singapore"
        case .tehran:
            "Institute of Geophysics, University of Tehran"
        case .turkey:
            "Diyanet, Turkey"
        }
    }

    var adhanMethod: CalculationMethod {
        switch self {
        case .muslimWorldLeague: .muslimWorldLeague
        case .egyptian: .egyptian
        case .karachi: .karachi
        case .ummAlQura: .ummAlQura
        case .dubai: .dubai
        case .moonsightingCommittee: .moonsightingCommittee
        case .northAmerica: .northAmerica
        case .kuwait: .kuwait
        case .qatar: .qatar
        case .singapore: .singapore
        case .tehran: .tehran
        case .turkey: .turkey
        }
    }
}

public enum AsrMadhab: String, CaseIterable, Codable, Identifiable, Sendable {
    case hanafi
    case shafi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .hanafi: "Hanafi"
        case .shafi: "Shafi’i"
        }
    }

    var adhanMadhab: Madhab {
        switch self {
        case .hanafi: .hanafi
        case .shafi: .shafi
        }
    }
}

public struct PrayerProfile: Equatable, Sendable {
    public let calculationMethod: CalculationMethodChoice
    public let asrMadhab: AsrMadhab

    public init(calculationMethod: CalculationMethodChoice, asrMadhab: AsrMadhab) {
        self.calculationMethod = calculationMethod
        self.asrMadhab = asrMadhab
    }

    public static let firstRunDefault = PrayerProfile(calculationMethod: .karachi, asrMadhab: .hanafi)
}

public enum Islamabad {
    public static let latitude = 33.6844
    public static let longitude = 73.0479
    public static let timeZoneIdentifier = "Asia/Karachi"

    public static var timeZone: TimeZone {
        // Asia/Karachi is an IANA time zone shipped by macOS.
        TimeZone(identifier: timeZoneIdentifier)!
    }

    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    public static func civilDateComponents(for date: Date) -> DateComponents {
        calendar.dateComponents([.year, .month, .day], from: date)
    }
}
