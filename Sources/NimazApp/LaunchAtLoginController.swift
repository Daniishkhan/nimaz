import Darwin
import Foundation

struct CommandResult: Equatable {
    let status: Int32
    let standardOutput: String
    let standardError: String

    init(status: Int32, standardOutput: String = "", standardError: String = "") {
        self.status = status
        self.standardOutput = standardOutput
        self.standardError = standardError
    }
}

protocol CommandRunning {
    func run(_ executable: String, arguments: [String]) throws -> CommandResult
}

struct ProcessCommandRunner: CommandRunning {
    func run(_ executable: String, arguments: [String]) throws -> CommandResult {
        let process = Process()
        let standardOutput = Pipe()
        let standardError = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = standardOutput
        process.standardError = standardError
        try process.run()
        process.waitUntilExit()

        return CommandResult(
            status: process.terminationStatus,
            standardOutput: String(decoding: standardOutput.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
            standardError: String(decoding: standardError.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        )
    }
}

protocol LaunchAgentFileStoring {
    func fileExists(at url: URL) -> Bool
    func data(at url: URL) throws -> Data
    func writeAtomically(_ data: Data, to url: URL) throws
    func removeItem(at url: URL) throws
}

final class FileManagerLaunchAgentFileStore: LaunchAgentFileStoring {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func fileExists(at url: URL) -> Bool {
        fileManager.fileExists(atPath: url.path)
    }

    func data(at url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    func writeAtomically(_ data: Data, to url: URL) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    func removeItem(at url: URL) throws {
        try fileManager.removeItem(at: url)
    }
}

enum LaunchAtLoginState: Equatable {
    case disabled
    case enabled
    case misconfigured(String)
    case error(String)

    var description: String {
        switch self {
        case .disabled: "Off"
        case .enabled: "On"
        case let .misconfigured(message), let .error(message): message
        }
    }
}

protocol LaunchAtLoginManaging: AnyObject {
    func status() -> LaunchAtLoginState
    func enable() -> LaunchAtLoginState
    func disable() -> LaunchAtLoginState
}

final class LaunchAtLoginController: LaunchAtLoginManaging {
    static let label = "com.danish.nimaz.launch-at-login"

    private let appBundleURL: URL
    private let homeDirectoryURL: URL
    private let agentURL: URL
    private let fileStore: any LaunchAgentFileStoring
    private let commandRunner: any CommandRunning
    private let userID: Int

    init(
        appBundleURL: URL = Bundle.main.bundleURL,
        homeDirectoryURL: URL = FileManager.default.homeDirectoryForCurrentUser,
        fileStore: any LaunchAgentFileStoring = FileManagerLaunchAgentFileStore(),
        commandRunner: any CommandRunning = ProcessCommandRunner(),
        userID: Int = Int(getuid())
    ) {
        self.appBundleURL = appBundleURL.standardizedFileURL
        self.homeDirectoryURL = homeDirectoryURL.standardizedFileURL
        self.agentURL = self.homeDirectoryURL
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.label).plist")
        self.fileStore = fileStore
        self.commandRunner = commandRunner
        self.userID = userID
    }

    func status() -> LaunchAtLoginState {
        guard fileStore.fileExists(at: agentURL) else {
            return .disabled
        }

        do {
            try validateInstalledAgent()
            let result = try commandRunner.run(
                "/bin/launchctl",
                arguments: ["print", serviceTarget]
            )
            guard result.status == 0 else {
                return .misconfigured("LaunchAgent is not loaded: \(commandMessage(result))")
            }
            return .enabled
        } catch let error as LaunchAtLoginConfigurationError {
            return .misconfigured(error.localizedDescription)
        } catch {
            return .error("Could not inspect launch at login: \(error.localizedDescription)")
        }
    }

    func enable() -> LaunchAtLoginState {
        do {
            // Validate the installed bundle before writing an agent that opens it at login.
            _ = try installedExecutableURL()
        } catch {
            return .misconfigured(error.localizedDescription)
        }

        guard !fileStore.fileExists(at: agentURL) else {
            return .misconfigured("A LaunchAgent file already exists. Disable it before enabling again.")
        }

        do {
            try fileStore.writeAtomically(try launchAgentData(), to: agentURL)
        } catch {
            return .error("Could not write the LaunchAgent plist: \(error.localizedDescription)")
        }

        do {
            let result = try commandRunner.run(
                "/bin/launchctl",
                arguments: ["bootstrap", "gui/\(userID)", agentURL.path]
            )
            guard result.status == 0 else {
                return failedEnable("Could not enable launch at login: \(commandMessage(result))")
            }
            return status()
        } catch {
            return failedEnable("Could not enable launch at login: \(error.localizedDescription)")
        }
    }

    func disable() -> LaunchAtLoginState {
        guard fileStore.fileExists(at: agentURL) else {
            return .disabled
        }

        let bootoutFailure: String?
        do {
            let result = try commandRunner.run(
                "/bin/launchctl",
                arguments: ["bootout", serviceTarget]
            )
            bootoutFailure = result.status == 0 ? nil : commandMessage(result)
        } catch {
            bootoutFailure = error.localizedDescription
        }

        do {
            try fileStore.removeItem(at: agentURL)
        } catch {
            let removalMessage = "Could not remove the LaunchAgent plist: \(error.localizedDescription)"
            if let bootoutFailure {
                return .error("Could not disable launch at login: \(bootoutFailure). \(removalMessage)")
            }
            return .error(removalMessage)
        }

        if let bootoutFailure {
            return .error("Launch at login is disabled because its LaunchAgent plist was removed, but launchctl bootout reported: \(bootoutFailure)")
        }
        return .disabled
    }

    private var serviceTarget: String {
        "gui/\(userID)/\(Self.label)"
    }

    private func installedExecutableURL() throws -> URL {
        let userApplicationsURL = homeDirectoryURL
            .appendingPathComponent("Applications", isDirectory: true)
            .standardizedFileURL
        let systemApplicationsURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
            .standardizedFileURL
        let parentURL = appBundleURL.deletingLastPathComponent().standardizedFileURL

        guard appBundleURL.pathExtension == "app",
              parentURL == userApplicationsURL || parentURL == systemApplicationsURL
        else {
            throw LaunchAtLoginConfigurationError.unstableAppPath
        }

        let executableURL = appBundleURL
            .appendingPathComponent("Contents/MacOS", isDirectory: true)
            .appendingPathComponent("NimazApp")
        guard fileStore.fileExists(at: executableURL) else {
            throw LaunchAtLoginConfigurationError.missingExecutable
        }
        return executableURL
    }

    private func validateInstalledAgent() throws {
        let data = try fileStore.data(at: agentURL)
        let propertyList: [String: Any]
        do {
            propertyList = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [String: Any] ?? [:]
        } catch {
            throw LaunchAtLoginConfigurationError.invalidAgentFile
        }

        // Check the bundle before comparing it so stale paths remain a configuration error.
        _ = try installedExecutableURL()
        let expectedArguments = launchProgramArguments
        guard propertyList["Label"] as? String == Self.label,
              let arguments = propertyList["ProgramArguments"] as? [String],
              arguments == expectedArguments,
              propertyList["RunAtLoad"] as? Bool == true
        else {
            throw LaunchAtLoginConfigurationError.invalidAgentFile
        }
    }

    private var launchProgramArguments: [String] {
        ["/usr/bin/open", "-gj", appBundleURL.path]
    }

    private func launchAgentData() throws -> Data {
        let propertyList: [String: Any] = [
            "Label": Self.label,
            "ProgramArguments": launchProgramArguments,
            "RunAtLoad": true,
        ]
        return try PropertyListSerialization.data(
            fromPropertyList: propertyList,
            format: .xml,
            options: 0
        )
    }

    private func failedEnable(_ message: String) -> LaunchAtLoginState {
        do {
            try fileStore.removeItem(at: agentURL)
            return .error(message)
        } catch {
            return .error("\(message) The newly written LaunchAgent plist could not be removed: \(error.localizedDescription)")
        }
    }

    private func commandMessage(_ result: CommandResult) -> String {
        let message = result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
        if !message.isEmpty { return message }
        let output = result.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !output.isEmpty { return output }
        return "launchctl exited with status \(result.status)."
    }
}

enum LaunchAtLoginConfigurationError: LocalizedError {
    case unstableAppPath
    case missingExecutable
    case invalidAgentFile

    var errorDescription: String? {
        switch self {
        case .unstableAppPath:
            "Install Nimaz in ~/Applications or /Applications before enabling launch at login."
        case .missingExecutable:
            "The installed Nimaz app is incomplete. Reinstall it before enabling launch at login."
        case .invalidAgentFile:
            "The existing LaunchAgent does not match this installed Nimaz app."
        }
    }
}
