import AppKit
import SwiftUI
import NimazCore

@main
struct NimazApp: App {
    @StateObject private var model = AppPresentationModel()

    var body: some Scene {
        MenuBarExtra {
            MenuPopoverView(model: model)
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        switch model.presentationState {
        case .needsSetup:
            Text("Setup required")
        case let .available(snapshot):
            HStack(spacing: 4) {
                Image(systemName: "moon.stars.fill")
                Text("\(snapshot.next.prayer.displayName) \(CountdownFormatter.string(until: snapshot.next.time, now: Date()))")
            }
        case .unavailable:
            Text("Times unavailable")
        }
    }
}

private struct MenuPopoverView: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch model.presentationState {
            case .needsSetup:
                OnboardingView(model: model)
            case let .available(snapshot):
                ScheduleView(model: model, snapshot: snapshot)
            case let .unavailable(message):
                UnavailableTimesView(model: model, message: message)
            }
        }
        .padding()
        .frame(width: 360)
        .onAppear {
            model.refreshForPopover()
        }
    }
}

private struct OnboardingView: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Setup required")
                .font(.title2.bold())
            Text("Confirm the calculation method and Asr madhab for Islamabad before viewing prayer times.")
                .fixedSize(horizontal: false, vertical: true)
            CalculationChoicesView(model: model)
            Button("Confirm setup") {
                model.confirmSetup()
            }
            .buttonStyle(.borderedProminent)
            QuitButton(model: model)
        }
    }
}

private struct ScheduleView: View {
    @ObservedObject var model: AppPresentationModel
    let snapshot: ScheduleSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Islamabad")
                .font(.title2.bold())
            if let date = Islamabad.calendar.date(from: snapshot.today.civilDate) {
                Text(IslamabadDateFormatter.dateString(for: date))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Next: \(snapshot.next.prayer.displayName)")
                    .font(.headline)
                Text("\(IslamabadDateFormatter.timeString(for: snapshot.next.time)) · \(CountdownFormatter.string(until: snapshot.next.time, now: Date()))")
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(spacing: 8) {
                ForEach(ObligatoryPrayer.allCases) { prayer in
                    PrayerTimeRow(
                        name: prayer.displayName,
                        time: snapshot.today.time(for: prayer),
                        emphasized: prayer == snapshot.next.prayer && snapshot.next.time == snapshot.today.time(for: prayer)
                    )
                }
                PrayerTimeRow(name: "Sunrise", time: snapshot.today.sunrise, emphasized: false, secondary: true)
            }

            Divider()
            SettingsView(model: model)
            LaunchAtLoginView(model: model)
            QuitButton(model: model)
        }
    }
}

private struct UnavailableTimesView: View {
    @ObservedObject var model: AppPresentationModel
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Times unavailable")
                .font(.title2.bold())
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SettingsView(model: model)
            LaunchAtLoginView(model: model)
            QuitButton(model: model)
        }
    }
}

private struct CalculationChoicesView: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Calculation method", selection: $model.selectedCalculationMethod) {
                ForEach(CalculationMethodChoice.allCases) { method in
                    Text(method.displayName).tag(method)
                }
            }
            Picker("Asr madhab", selection: $model.selectedAsrMadhab) {
                ForEach(AsrMadhab.allCases) { madhab in
                    Text(madhab.displayName).tag(madhab)
                }
            }
        }
    }
}

private struct PrayerTimeRow: View {
    let name: String
    let time: Date
    let emphasized: Bool
    var secondary = false

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Text(IslamabadDateFormatter.timeString(for: time))
                .monospacedDigit()
        }
        .fontWeight(emphasized ? .semibold : .regular)
        .foregroundStyle(secondary ? .secondary : .primary)
    }
}

private struct SettingsView: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        DisclosureGroup("Settings") {
            CalculationChoicesView(model: model)
                .padding(.top, 4)
                .onChange(of: model.selectedCalculationMethod, initial: false) { _, _ in
                    model.saveSettings()
                }
                .onChange(of: model.selectedAsrMadhab, initial: false) { _, _ in
                    model.saveSettings()
                }
        }
    }
}

private struct LaunchAtLoginView: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Launch at login")
                .font(.headline)
            switch model.launchAtLoginState {
            case .disabled:
                Text("Off")
                    .foregroundStyle(.secondary)
                Button("Enable launch at login") {
                    model.enableLaunchAtLogin()
                }
            case .enabled:
                Text("On")
                    .foregroundStyle(.secondary)
                Button("Disable launch at login") {
                    model.disableLaunchAtLogin()
                }
            case let .misconfigured(message), let .error(message):
                Text(message)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Disable launch at login") {
                    model.disableLaunchAtLogin()
                }
                Button("Refresh status") {
                    model.refreshLaunchAtLoginStatus()
                }
            }
        }
    }
}

private struct QuitButton: View {
    @ObservedObject var model: AppPresentationModel

    var body: some View {
        Button("Quit Nimaz") {
            model.shutdownForTermination()
            NSApplication.shared.terminate(nil)
        }
    }
}
