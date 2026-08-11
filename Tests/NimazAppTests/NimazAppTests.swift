import Foundation
import XCTest
@testable import NimazApp
@testable import NimazCore

final class PreferencesStoreTests: XCTestCase {
    func testFreshPreferencesRequireSetupWithFirstRunControlsRemainingInMemoryOnly() {
        let defaults = FakeDefaults()
        let store = UserDefaultsPreferencesStore(defaults: defaults)

        XCTAssertEqual(store.loadProfile(), .needsSetup)
        XCTAssertTrue(defaults.values.isEmpty)
    }

    func testCompleteKnownPreferencesLoadProfile() {
        let defaults = FakeDefaults(values: [
            "setupComplete": true,
            "calculationMethod": "karachi",
            "asrMadhab": "hanafi",
        ])
        let store = UserDefaultsPreferencesStore(defaults: defaults)

        XCTAssertEqual(store.loadProfile(), .complete(.firstRunDefault))
    }

    func testPartialOrCorruptCompletedPreferencesReturnToSetup() {
        let partial = FakeDefaults(values: [
            "setupComplete": true,
            "calculationMethod": "karachi",
        ])
        XCTAssertEqual(UserDefaultsPreferencesStore(defaults: partial).loadProfile(), .needsSetup)

        let corrupt = FakeDefaults(values: [
            "setupComplete": true,
            "calculationMethod": "unsupported-method",
            "asrMadhab": "hanafi",
        ])
        XCTAssertEqual(UserDefaultsPreferencesStore(defaults: corrupt).loadProfile(), .needsSetup)
    }

    func testSaveWritesBothChoicesBeforeCompletion() {
        let defaults = FakeDefaults()
        let store = UserDefaultsPreferencesStore(defaults: defaults)

        store.save(profile: .firstRunDefault)

        XCTAssertEqual(defaults.writtenKeys, ["calculationMethod", "asrMadhab", "setupComplete"])
        XCTAssertEqual(store.loadProfile(), .complete(.firstRunDefault))
    }
}

final class LaunchAtLoginControllerTests: XCTestCase {
    func testDisabledWhenNoLaunchAgentFileExists() {
        let fixture = makeFixture()

        XCTAssertEqual(fixture.controller.status(), .disabled)
    }

    func testEnableWritesAgentForInstalledBundleAndBootstrapsIt() throws {
        let fixture = makeFixture(results: [.success(CommandResult(status: 0)), .success(CommandResult(status: 0))])

        XCTAssertEqual(fixture.controller.enable(), .enabled)
        XCTAssertEqual(fixture.runner.invocations.count, 2)
        XCTAssertEqual(fixture.runner.invocations[0].0, "/bin/launchctl")
        XCTAssertEqual(fixture.runner.invocations[0].1, ["bootstrap", "gui/501", fixture.agentURL.path])
        XCTAssertEqual(fixture.runner.invocations[1].0, "/bin/launchctl")
        XCTAssertEqual(fixture.runner.invocations[1].1, ["print", "gui/501/com.danish.nimaz.launch-at-login"])

        let data = try XCTUnwrap(fixture.files.files[fixture.agentURL.path])
        let plist = try XCTUnwrap(
            try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
        )
        XCTAssertEqual(plist["Label"] as? String, "com.danish.nimaz.launch-at-login")
        XCTAssertEqual(
            plist["ProgramArguments"] as? [String],
            ["/usr/bin/open", "-gj", fixture.appBundleURL.path]
        )
        XCTAssertEqual(plist["RunAtLoad"] as? Bool, true)
    }

    func testDisableBootsOutThenRemovesAgent() {
        let fixture = makeFixture(results: [.success(CommandResult(status: 0))])
        fixture.files.files[fixture.agentURL.path] = Data("agent".utf8)

        XCTAssertEqual(fixture.controller.disable(), .disabled)
        XCTAssertEqual(fixture.runner.invocations.count, 1)
        XCTAssertEqual(fixture.runner.invocations[0].0, "/bin/launchctl")
        XCTAssertEqual(fixture.runner.invocations[0].1, ["bootout", "gui/501/com.danish.nimaz.launch-at-login"])
        XCTAssertNil(fixture.files.files[fixture.agentURL.path])
    }

    func testRawExecutableOrUnstableBundleIsRejected() {
        let home = URL(fileURLWithPath: "/tmp/nimaz-tests", isDirectory: true)
        let files = FakeLaunchAgentFiles()
        let runner = FakeCommandRunner()
        let controller = LaunchAtLoginController(
            appBundleURL: URL(fileURLWithPath: "/tmp/nimaz-tests/.build/debug/NimazApp"),
            homeDirectoryURL: home,
            fileStore: files,
            commandRunner: runner,
            userID: 501
        )

        guard case .misconfigured = controller.enable() else {
            return XCTFail("Expected unstable path to be rejected")
        }
        XCTAssertTrue(runner.invocations.isEmpty)
    }

    func testStaleAgentPathIsMisconfiguredAndCommandFailureIsVisible() throws {
        let stale = makeFixture()
        stale.files.files[stale.agentURL.path] = try agentData(programArguments: ["/tmp/old/NimazApp"])

        guard case .misconfigured = stale.controller.status() else {
            return XCTFail("Expected stale program path to be misconfigured")
        }
        XCTAssertTrue(stale.runner.invocations.isEmpty)

        let failedBootstrap = makeFixture(results: [.success(CommandResult(status: 1, standardError: "bootstrap failed"))])
        guard case .error = failedBootstrap.controller.enable() else {
            return XCTFail("Expected bootstrap failure to be visible")
        }
        XCTAssertNil(failedBootstrap.files.files[failedBootstrap.agentURL.path])

        let inspectionFailure = makeFixture(results: [.failure(FakeCommandError.failed)])
        inspectionFailure.files.files[inspectionFailure.agentURL.path] = try agentData(
            programArguments: ["/usr/bin/open", "-gj", inspectionFailure.appBundleURL.path]
        )
        guard case .error = inspectionFailure.controller.status() else {
            return XCTFail("Expected a thrown launchctl failure to be visible")
        }
    }

    func testLegacyAgentWithoutRunAtLoadIsMisconfigured() throws {
        let fixture = makeFixture()
        fixture.files.files[fixture.agentURL.path] = try agentData(
            programArguments: ["/usr/bin/open", "-gj", fixture.appBundleURL.path],
            runAtLoad: false
        )

        guard case .misconfigured = fixture.controller.status() else {
            return XCTFail("Expected a non-launching legacy agent to be misconfigured")
        }
        XCTAssertTrue(fixture.runner.invocations.isEmpty)
    }

    func testDisableRemovesStaleAgentEvenWhenBootoutFails() throws {
        let fixture = makeFixture(results: [.success(CommandResult(status: 1, standardError: "not loaded"))])
        fixture.files.files[fixture.agentURL.path] = try agentData(
            programArguments: ["/usr/bin/open", "-gj", fixture.appBundleURL.path]
        )

        guard case let .error(message) = fixture.controller.disable() else {
            return XCTFail("Expected bootout failure to be visible")
        }
        XCTAssertTrue(message.contains("Launch at login is disabled"))
        XCTAssertTrue(message.contains("not loaded"))
        XCTAssertNil(fixture.files.files[fixture.agentURL.path])
    }

    func testBootstrapCleanupFailureIsReported() {
        let fixture = makeFixture(results: [.success(CommandResult(status: 1, standardError: "bootstrap failed"))])
        fixture.files.removalError = FakeFileError.removeFailed

        guard case let .error(message) = fixture.controller.enable() else {
            return XCTFail("Expected bootstrap cleanup failure to be visible")
        }
        XCTAssertTrue(message.contains("could not be removed"))
        XCTAssertNotNil(fixture.files.files[fixture.agentURL.path])
    }

    private func makeFixture(
        results: [Result<CommandResult, Error>] = []
    ) -> LaunchFixture {
        let home = URL(fileURLWithPath: "/tmp/nimaz-tests", isDirectory: true)
        let app = home.appendingPathComponent("Applications/Nimaz.app", isDirectory: true)
        let executable = app.appendingPathComponent("Contents/MacOS/NimazApp")
        let agentURL = home
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("com.danish.nimaz.launch-at-login.plist")
        let files = FakeLaunchAgentFiles(existingPaths: [executable.path])
        let runner = FakeCommandRunner(results: results)
        let controller = LaunchAtLoginController(
            appBundleURL: app,
            homeDirectoryURL: home,
            fileStore: files,
            commandRunner: runner,
            userID: 501
        )
        return LaunchFixture(
            controller: controller,
            files: files,
            runner: runner,
            appBundleURL: app,
            executableURL: executable,
            agentURL: agentURL
        )
    }

    private func agentData(programArguments: [String], runAtLoad: Bool = true) throws -> Data {
        try PropertyListSerialization.data(
            fromPropertyList: [
                "Label": "com.danish.nimaz.launch-at-login",
                "ProgramArguments": programArguments,
                "RunAtLoad": runAtLoad,
            ],
            format: .xml,
            options: 0
        )
    }
}

private final class FakeDefaults: KeyValueStoring {
    var values: [String: Any]
    private(set) var writtenKeys: [String] = []

    init(values: [String: Any] = [:]) {
        self.values = values
    }

    func object(forKey defaultName: String) -> Any? {
        values[defaultName]
    }

    func set(_ value: Any?, forKey defaultName: String) {
        values[defaultName] = value
        writtenKeys.append(defaultName)
    }

    func removeObject(forKey defaultName: String) {
        values.removeValue(forKey: defaultName)
    }
}

private final class FakeLaunchAgentFiles: LaunchAgentFileStoring {
    var files: [String: Data] = [:]
    var removalError: Error?
    private var existingPaths: Set<String>

    init(existingPaths: Set<String> = []) {
        self.existingPaths = existingPaths
    }

    func fileExists(at url: URL) -> Bool {
        existingPaths.contains(url.path) || files[url.path] != nil
    }

    func data(at url: URL) throws -> Data {
        guard let data = files[url.path] else { throw CocoaError(.fileNoSuchFile) }
        return data
    }

    func writeAtomically(_ data: Data, to url: URL) throws {
        files[url.path] = data
    }

    func removeItem(at url: URL) throws {
        if let removalError {
            throw removalError
        }
        files.removeValue(forKey: url.path)
    }
}

private enum FakeFileError: Error {
    case removeFailed
}

private enum FakeCommandError: Error {
    case failed
}

private final class FakeCommandRunner: CommandRunning {
    var results: [Result<CommandResult, Error>]
    private(set) var invocations: [(String, [String])] = []

    init(results: [Result<CommandResult, Error>] = []) {
        self.results = results
    }

    func run(_ executable: String, arguments: [String]) throws -> CommandResult {
        invocations.append((executable, arguments))
        guard !results.isEmpty else { return CommandResult(status: 0) }
        return try results.removeFirst().get()
    }
}

private struct LaunchFixture {
    let controller: LaunchAtLoginController
    let files: FakeLaunchAgentFiles
    let runner: FakeCommandRunner
    let appBundleURL: URL
    let executableURL: URL
    let agentURL: URL
}
