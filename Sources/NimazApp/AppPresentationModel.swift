import AppKit
import Combine
import Foundation
import NimazCore

@MainActor
enum PrayerPresentationState: Equatable {
    case needsSetup
    case available(ScheduleSnapshot)
    case unavailable(String)
}

@MainActor
final class AppPresentationModel: ObservableObject {
    @Published private(set) var presentationState: PrayerPresentationState = .needsSetup
    @Published var selectedCalculationMethod = PrayerProfile.firstRunDefault.calculationMethod
    @Published var selectedAsrMadhab = PrayerProfile.firstRunDefault.asrMadhab
    @Published private(set) var launchAtLoginState: LaunchAtLoginState = .disabled

    private let preferences: any PreferencesStoring
    private let scheduleService: PrayerScheduleService
    private let launchAtLogin: any LaunchAtLoginManaging
    private var ticker: Timer?
    private var applicationNotificationToken: NSObjectProtocol?
    private var wakeNotificationToken: NSObjectProtocol?

    init(
        preferences: any PreferencesStoring = UserDefaultsPreferencesStore(),
        scheduleService: PrayerScheduleService = PrayerScheduleService(),
        launchAtLogin: any LaunchAtLoginManaging = LaunchAtLoginController(),
        startsTicker: Bool = true
    ) {
        self.preferences = preferences
        self.scheduleService = scheduleService
        self.launchAtLogin = launchAtLogin
        refresh()
        refreshLaunchAtLoginStatus()

        if startsTicker {
            startTicker()
            observeSystemRefreshes()
        }
    }

    /// The `NimazApp` StateObject owns this model for the app process lifetime.
    /// Explicit Quit calls this main-actor method; other termination paths are cleaned up by process teardown.
    func shutdownForTermination() {
        ticker?.invalidate()
        ticker = nil

        if let applicationNotificationToken {
            NotificationCenter.default.removeObserver(applicationNotificationToken)
            self.applicationNotificationToken = nil
        }
        if let wakeNotificationToken {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeNotificationToken)
            self.wakeNotificationToken = nil
        }
    }

    func confirmSetup() {
        let profile = PrayerProfile(
            calculationMethod: selectedCalculationMethod,
            asrMadhab: selectedAsrMadhab
        )
        preferences.save(profile: profile)
        refresh()
    }

    func saveSettings() {
        guard case .complete = preferences.loadProfile() else { return }
        let profile = PrayerProfile(
            calculationMethod: selectedCalculationMethod,
            asrMadhab: selectedAsrMadhab
        )
        preferences.save(profile: profile)
        refresh()
    }

    func refresh(now: Date = Date()) {
        switch preferences.loadProfile() {
        case .needsSetup:
            presentationState = .needsSetup
            selectedCalculationMethod = PrayerProfile.firstRunDefault.calculationMethod
            selectedAsrMadhab = PrayerProfile.firstRunDefault.asrMadhab
        case let .complete(profile):
            selectedCalculationMethod = profile.calculationMethod
            selectedAsrMadhab = profile.asrMadhab
            do {
                presentationState = .available(try scheduleService.snapshot(at: now, profile: profile))
            } catch {
                presentationState = .unavailable(error.localizedDescription)
            }
        }
    }

    func refreshForPopover() {
        refresh()
        refreshLaunchAtLoginStatus()
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLoginState = launchAtLogin.status()
    }

    func enableLaunchAtLogin() {
        launchAtLoginState = launchAtLogin.enable()
    }

    func disableLaunchAtLogin() {
        launchAtLoginState = launchAtLogin.disable()
    }

    private func startTicker() {
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func observeSystemRefreshes() {
        let applicationToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
                self?.refreshLaunchAtLoginStatus()
            }
        }
        let wakeToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
                self?.refreshLaunchAtLoginStatus()
            }
        }
        applicationNotificationToken = applicationToken
        wakeNotificationToken = wakeToken
    }
}
