import XCTest
import SwiftUI
import LimitsCore
@testable import Limits

final class StoreTests: XCTestCase {
    @MainActor func testPaletteIsAchromaticInBothAppearances() {
        for name in [NSAppearance.Name.darkAqua, .aqua] {
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                for color in [Palette.background, Palette.surface, Palette.raised, Palette.line, Palette.text, Palette.secondary] {
                    let rgb = NSColor(color).usingColorSpace(.sRGB)!
                    XCTAssertEqual(rgb.redComponent, rgb.greenComponent, accuracy: 0.001)
                    XCTAssertEqual(rgb.greenComponent, rgb.blueComponent, accuracy: 0.001)
                }
            }
        }
    }

    @MainActor func testNativeScrollersStayDisabledWithOverflow() async throws {
        _ = NSApplication.shared
        let suite = "LimitsTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        store.accounts = (0..<8).map { Account(id: "\($0)", title: "Codex", subtitle: "demo@example.com", sources: ["Codex"], token: "fake", accountID: nil) }
        func scrollViews(in view: NSView) -> [NSScrollView] {
            (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap { scrollViews(in: $0) }
        }
        for settings in [false, true] {
            store.settings = settings
            let host = NSHostingView(rootView: Panel(store: store))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 560), styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let scrollers = scrollViews(in: host)
            XCTAssertFalse(scrollers.isEmpty)
            for scroll in scrollers {
                scroll.scrollerStyle = .legacy
                scroll.layoutSubtreeIfNeeded()
                XCTAssertFalse(scroll.hasVerticalScroller)
                XCTAssertFalse(scroll.hasHorizontalScroller)
            }
        }
    }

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

    @MainActor func testOverviewSeparatesPeriodsAndExcludesUnavailableAccounts() async throws {
        let suite = "LimitsTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        let now = Date.now
        for id in ["a", "b", "free", "hidden", "error", "stale", "missing"] {
            store.accounts.append(Account(id: id, title: "Codex", subtitle: id, sources: ["Codex"], token: "fake", accountID: nil))
            if id == "missing" { continue }
            store.usage[id] = Usage(plan: id == "free" ? "free" : "plus", windows: [
                UsageWindow(title: id == "free" ? "30 дней" : "5 часов", used: id == "b" ? 60 : 20, resetsAt: nil)
            ], fetchedAt: id == "stale" ? now.addingTimeInterval(-3600) : now)
        }
        store.hidden = ["hidden"]
        store.errors["error"] = "Offline"
        let summary = store.overview(at: now)
        XCTAssertEqual(summary.accounts, 3)
        XCTAssertEqual(summary.rows.count, 2)
        XCTAssertEqual(summary.rows[0].window.title, "5 часов")
        XCTAssertEqual(summary.rows[0].window.remaining, 60)
        XCTAssertEqual(summary.rows[0].count, 2)
        XCTAssertEqual(summary.rows[1].window.title, "30 дней")
        XCTAssertEqual(summary.rows[1].window.remaining, 80)
        XCTAssertNil(summary.rows[0].window.resetsAt)
        store.hidden = Set(store.accounts.map(\.id))
        XCTAssertTrue(store.overview(at: now).rows.isEmpty)
        XCTAssertEqual(store.overview(at: now).accounts, 0)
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
                view.frame = NSRect(x: 0, y: 0, width: 400, height: 560)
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
