import XCTest
import SwiftUI
import LimitsCore
@testable import Limits

final class StoreTests: XCTestCase {
    @MainActor func testVisibilityPinningAndPersistence() async throws {
        let suite = "LimitsTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        let account = Account(id: "test", title: "Codex", subtitle: "demo@example.com", sources: ["Codex"], token: "fake", accountID: nil)
        store.accounts = [account]
        store.usage[account.id] = Usage(plan: "plus", windows: [UsageWindow(title: "5 часов", used: 24, resetsAt: nil)])
        store.setPinned(account.id, true)
        XCTAssertEqual(store.menuTitle, "C 76%")
        store.errors[account.id] = "Offline"
        XCTAssertEqual(store.menuTitle, "C —")
        store.errors.removeAll()
        store.setVisible(account.id, false)
        XCTAssertTrue(store.visible.isEmpty)
        XCTAssertEqual(store.menuTitle, "")
        let restored = Store(defaults: defaults)
        XCTAssertTrue(restored.hidden.contains(account.id))
        XCTAssertTrue(restored.pinned.contains(account.id))
        store.compact = true
        XCTAssertEqual(store.menuTitle, "")
    }

    @MainActor func testStaleMenuValueIsNotPresentedAsLive() async throws {
        let suite = "LimitsTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        let account = Account(id: "test", title: "Codex", subtitle: "demo", sources: ["OpenCode"], token: "fake", accountID: nil)
        store.accounts = [account]; store.pinned = [account.id]
        store.usage[account.id] = Usage(plan: "plus", windows: [UsageWindow(title: "5 часов", used: 20, resetsAt: nil)], fetchedAt: Date(timeIntervalSinceNow: -3600))
        XCTAssertEqual(store.menuTitle, "O —")
    }

    @MainActor func testRenderPanels() async throws {
        // Render the actual SwiftUI hierarchy with synthetic data. No account files or network.
        _ = NSApplication.shared
        let suite = "LimitsTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        for i in 0..<2 {
            let account = Account(id: "test\(i)", title: "Codex", subtitle: i == 0 ? "personal@example.com" : "work@example.com", sources: i == 0 ? ["Codex", "OpenCode"] : ["OpenCode"], token: "fake", accountID: nil)
            store.accounts.append(account)
            store.usage[account.id] = Usage(plan: "plus", windows: [
                UsageWindow(title: "5 часов", used: i == 0 ? 12 : 93, resetsAt: .now.addingTimeInterval(7800)),
                UsageWindow(title: "Неделя", used: i == 0 ? 34 : 47, resetsAt: .now.addingTimeInterval(280000))
            ])
        }
        store.pinned = ["test0"]; store.lastUpdated = .now
        for dark in [true, false] {
            for settings in [false, true] {
                store.settings = settings
                let view = NSHostingView(rootView: Panel(store: store).environment(\.colorScheme, dark ? .dark : .light))
                view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                view.frame = NSRect(x: 0, y: 0, width: 364, height: settings ? 570 : 475)
                view.layoutSubtreeIfNeeded()
                let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: bitmap)
                let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                if let folder = ProcessInfo.processInfo.environment["LIMITS_TEST_SNAPSHOTS"] {
                    let url = URL(fileURLWithPath: folder).appendingPathComponent("limits-\(dark ? "dark" : "light")-\(settings ? "settings" : "panel").png")
                    try data.write(to: url)
                }
                XCTAssertGreaterThan(data.count, 1000)
            }
        }
    }
}
