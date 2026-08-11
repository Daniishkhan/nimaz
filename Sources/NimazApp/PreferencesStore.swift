import Foundation
import NimazCore

protocol KeyValueStoring: AnyObject {
    func object(forKey defaultName: String) -> Any?
    func set(_ value: Any?, forKey defaultName: String)
    func removeObject(forKey defaultName: String)
}

extension UserDefaults: KeyValueStoring {}

enum StoredProfileState: Equatable {
    case needsSetup
    case complete(PrayerProfile)
}

protocol PreferencesStoring: AnyObject {
    func loadProfile() -> StoredProfileState
    func save(profile: PrayerProfile)
}

final class UserDefaultsPreferencesStore: PreferencesStoring {
    private enum Key {
        static let setupComplete = "setupComplete"
        static let calculationMethod = "calculationMethod"
        static let asrMadhab = "asrMadhab"
    }

    private let defaults: any KeyValueStoring

    init(defaults: any KeyValueStoring = UserDefaults.standard) {
        self.defaults = defaults
    }

    func loadProfile() -> StoredProfileState {
        guard defaults.object(forKey: Key.setupComplete) as? Bool == true,
              let methodRawValue = defaults.object(forKey: Key.calculationMethod) as? String,
              let madhabRawValue = defaults.object(forKey: Key.asrMadhab) as? String,
              let method = CalculationMethodChoice(rawValue: methodRawValue),
              let madhab = AsrMadhab(rawValue: madhabRawValue)
        else {
            return .needsSetup
        }

        return .complete(PrayerProfile(calculationMethod: method, asrMadhab: madhab))
    }

    func save(profile: PrayerProfile) {
        // Write both choices before the completion marker so an interrupted first-run write is never accepted.
        defaults.set(profile.calculationMethod.rawValue, forKey: Key.calculationMethod)
        defaults.set(profile.asrMadhab.rawValue, forKey: Key.asrMadhab)
        defaults.set(true, forKey: Key.setupComplete)
    }
}
