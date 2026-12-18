import XCTest
@testable import LimitsCore

final class CoreTests: XCTestCase {
    func testWindowsAndReset() throws {
        let json = #"{"plan_type":"plus","rate_limit":{"primary_window":{"used_percent":12,"limit_window_seconds":18000,"reset_at":1900000000},"secondary_window":{"used_percent":99.3,"limit_window_seconds":604800,"reset_after_seconds":600}}}"#
        let result = try Usage.decode(Data(json.utf8), now: Date(timeIntervalSince1970: 1000))
        XCTAssertEqual(result.plan, "plus")
        XCTAssertEqual(result.windows.map(\.remaining), [88, 0])
        XCTAssertEqual(result.windows.map(\.title), ["5 часов", "Неделя"])
        XCTAssertEqual(result.windows[1].resetsAt, Date(timeIntervalSince1970: 1600))
    }
    func testMissingWindowsAreNotZero() {
        XCTAssertThrowsError(try Usage.decode(Data(#"{"rate_limit":null}"#.utf8)))
    }
    func testClamp() {
        XCTAssertEqual(UsageWindow(title: "x", used: 130, resetsAt: nil).remaining, 0)
        XCTAssertEqual(UsageWindow(title: "x", used: -20, resetsAt: nil).remaining, 100)
    }
    func testAdditionalLimits() throws {
        let data = Data(#"{"additional_rate_limits":[{"limit_name":"Spark","rate_limit":{"primary_window":{"used_percent":30,"limit_window_seconds":18000}}}]}"#.utf8)
        XCTAssertEqual(try Usage.decode(data).windows.first?.title, "Spark · 5 часов")
    }
    func testDiscoveryDeduplicatesAndSkipsDisabled() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".codex"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".opencode"), withIntermediateDirectories: true)
        try Data(#"{"tokens":{"access_token":"fake","account_id":"one"}}"#.utf8).write(to: home.appendingPathComponent(".codex/auth.json"))
        try Data(#"{"accounts":[{"accessToken":"fake","accountId":"one"},{"accessToken":"fake2","accountId":"two","enabled":false},{"accessToken":"fake3","accountId":"three"}]}"#.utf8).write(to: home.appendingPathComponent(".opencode/oc-codex-multi-auth-accounts.json"))
        let result = Discovery.scan(home: home, environment: [:])
        XCTAssertEqual(result.accounts.count, 2)
        XCTAssertEqual(result.accounts.first?.sources, ["Codex", "OpenCode"])
        XCTAssertTrue(result.warnings.isEmpty)
    }
    func testMalformedFileProducesWarning() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".codex"), withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: home.appendingPathComponent(".codex/auth.json"))
        let result = Discovery.scan(home: home, environment: [:])
        XCTAssertEqual(result.warnings.count, 1)
        XCTAssertTrue(result.accounts.isEmpty)
    }
}
