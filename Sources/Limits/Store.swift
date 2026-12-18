import AppKit
import SwiftUI
import ServiceManagement
import LimitsCore

@MainActor
final class Store: ObservableObject {
    @Published var accounts: [Account] = []
    @Published var usage: [String: Usage] = [:]
    @Published var errors: [String: String] = [:]
    @Published var warnings: [String] = []
    @Published var refreshing = false
    @Published var settings = false
    @Published var lastUpdated: Date?
    @Published var hidden: Set<String> { didSet { defaults.set(Array(hidden), forKey: "hidden"); changed?() } }
    @Published var pinned: Set<String> { didSet { defaults.set(Array(pinned), forKey: "pinned"); changed?() } }
    @Published var compact: Bool { didSet { defaults.set(compact, forKey: "compact"); changed?() } }
    @Published var interval: Double { didSet { defaults.set(interval, forKey: "interval"); restartTimer() } }
    @Published var loginError: String?
    @Published var loginEnabled = SMAppService.mainApp.status == .enabled
    var changed: (() -> Void)?
    private let defaults: UserDefaults
    private let client = UsageClient()
    private var timer: Task<Void, Never>?
    private var work: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hidden = Set(defaults.stringArray(forKey: "hidden") ?? [])
        pinned = Set(defaults.stringArray(forKey: "pinned") ?? [])
        compact = defaults.bool(forKey: "compact")
        let stored = defaults.double(forKey: "interval")
        interval = [60.0, 180, 300, 600].contains(stored) ? stored : 180
    }
    var visible: [Account] { accounts.filter { !hidden.contains($0.id) } }
    func overview(at now: Date = .now) -> (rows: [(window: UsageWindow, count: Int)], accounts: Int) {
        let current = visible.compactMap { account -> Usage? in
            guard errors[account.id] == nil, let value = usage[account.id],
                  now.timeIntervalSince(value.fetchedAt) < interval * 2 + 30 else { return nil }
            return value
        }
        var titles: [String] = []
        var groups: [String: [Double]] = [:]
        for value in current {
            var seen: Set<String> = []
            for window in value.windows where seen.insert(window.title).inserted {
                if groups[window.title] == nil { titles.append(window.title) }
                groups[window.title, default: []].append(window.used)
            }
        }
        return (titles.map { title in
            let values = groups[title]!
            return (UsageWindow(title: title, used: values.reduce(0, +) / Double(values.count), resetsAt: nil), values.count)
        }, current.count)
    }
    var menuTitle: String {
        if compact { return "" }
        let items = visible.filter { pinned.contains($0.id) }
        return items.map { account in
            let initial = account.sources.contains("Codex") ? "C" : "O"
            guard errors[account.id] == nil, let value = usage[account.id]?.windows.first,
                  let fetched = usage[account.id]?.fetchedAt, Date.now.timeIntervalSince(fetched) < interval * 2 + 30 else { return "\(initial) —" }
            return "\(initial) \(value.remaining)%"
        }.joined(separator: "  ·  ")
    }
    func start() { refresh(); restartTimer() }
    func restartTimer() {
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                let delay = self?.interval ?? 180
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.refresh()
            }
        }
    }
    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        work = Task {
            let discovered = await Task.detached(priority: .utility) { Discovery.scan() }.value
            accounts = discovered.accounts; warnings = discovered.warnings
            if defaults.object(forKey: "pinned") == nil, let first = accounts.first { pinned = [first.id] }
            let currentIDs = Set(accounts.map(\.id))
            usage = usage.filter { currentIDs.contains($0.key) }
            errors = errors.filter { currentIDs.contains($0.key) }
            let targets = visible
            await withTaskGroup(of: (String, Usage?, String?).self) { group in
                for account in targets {
                    group.addTask { [client] in
                        do { return (account.id, try await client.fetch(account), nil) }
                        catch let error as FetchError { return (account.id, nil, error.localizedDescription) }
                        catch { return (account.id, nil, "Нет соединения. Проверь интернет") }
                    }
                }
                for await (id, result, error) in group {
                    if let result { usage[id] = result }
                    errors[id] = error
                    changed?()
                }
            }
            lastUpdated = .now; refreshing = false; changed?()
        }
    }
    func setVisible(_ id: String, _ show: Bool) {
        if show { hidden.remove(id); refresh() } else { hidden.insert(id) }
    }
    func setPinned(_ id: String, _ pin: Bool) {
        if pin { pinned.insert(id) } else { pinned.remove(id) }
    }
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginEnabled = SMAppService.mainApp.status == .enabled
            loginError = SMAppService.mainApp.status == .requiresApproval ? "Разреши запуск в Системных настройках → Основные → Объекты входа" : nil
        } catch { loginError = "Не удалось изменить автозапуск. Проверь Объекты входа в настройках macOS." }
    }
}
