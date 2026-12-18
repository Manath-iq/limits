import AppKit
import SwiftUI
import LimitsCore

@main
enum LimitsMain {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            Task {
                let scan = Discovery.scan()
                print("Discovered \(scan.accounts.count) unique accounts. Warnings: \(scan.warnings.count).")
                let client = UsageClient()
                for (i, account) in scan.accounts.enumerated() {
                    do {
                        let result = try await client.fetch(account)
                        print("Account \(i + 1) [\(account.sources.joined(separator: "+"))] \(result.plan): " + result.windows.map { "\($0.title) \($0.remaining)% remaining" }.joined(separator: ", "))
                    } catch { print("Account \(i + 1): \(error.localizedDescription)") }
                }
                exit(0)
            }
            RunLoop.main.run()
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        withExtendedLifetime(delegate) {}
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private let store = Store()
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "site.manath.Limits")
        if others.contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            NSApplication.shared.terminate(nil); return
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "chart.bar.xaxis", accessibilityDescription: "Limits")
            button.image?.isTemplate = true
            button.imagePosition = .imageLeading
            button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            button.target = self; button.action = #selector(toggle)
            button.toolTip = "Limits · остаток лимитов"
        }
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: Panel(store: store))
        store.changed = { [weak self] in self?.updateTitle() }
        store.start()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.store.refresh() }
        }
        updateTitle()
        if CommandLine.arguments.contains("--show") { toggle() }
    }
    func updateTitle() {
        let title = store.menuTitle
        item.button?.title = title.isEmpty ? "" : "  " + title
        item.button?.setAccessibilityLabel("Limits. \(title)")
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { toggle() }
        return true
    }
    @objc func toggle() {
        if popover.isShown { popover.performClose(nil) }
        else if let button = item.button {
            NSApplication.shared.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            // Opening with the pointer should not select the first button.
            popover.contentViewController?.view.window?.makeFirstResponder(nil)
            if let date = store.lastUpdated, Date.now.timeIntervalSince(date) > store.interval { store.refresh() }
        }
    }
}
