#if DEBUG
import XCTest
@testable import ClipApp

@MainActor
final class DebugHooksTests: XCTestCase {
    private let token = "0123456789abcdef0123456789abcdef"

    func testHooksStayOffWithoutALaunchToken() throws {
        let suite = "clip-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertNil(DebugHooks.launchToken(from: defaults))
        defaults.set("short", forKey: "debugHooksToken")
        XCTAssertNil(DebugHooks.launchToken(from: defaults), "a guessable token must not turn the hooks on")
        defaults.set(token, forKey: "debugHooksToken")
        XCTAssertEqual(DebugHooks.launchToken(from: defaults), token)
    }

    func testCommandsNeedTheToken() {
        XCTAssertEqual(DebugHooks.command(in: "\(token) show", token: token), "show")
        XCTAssertEqual(DebugHooks.command(in: "\(token) query:a b", token: token), "query:a b")
        XCTAssertNil(DebugHooks.command(in: "show", token: token))
        XCTAssertNil(DebugHooks.command(in: "fedcba9876543210fedcba9876543210 show", token: token))
        XCTAssertNil(DebugHooks.command(in: "\(token)snapshot:/tmp/x.png", token: token))
    }
}
#endif
