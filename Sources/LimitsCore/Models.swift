import Foundation

public struct Account: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public var sources: [String]
    public var token: String
    public let accountID: String?
    public let enabled: Bool

    public init(id: String, title: String, subtitle: String, sources: [String], token: String, accountID: String?, enabled: Bool = true) {
        self.id = id; self.title = title; self.subtitle = subtitle
        self.sources = sources; self.token = token; self.accountID = accountID; self.enabled = enabled
    }
}

public struct UsageWindow: Identifiable, Sendable, Equatable {
    public var id: String { title }
    public let title: String
    public let used: Double
    public let resetsAt: Date?
    public var remaining: Int { Int((100 - used).rounded(.down)) }

    public init(title: String, used: Double, resetsAt: Date?) {
        self.title = title; self.used = min(100, max(0, used)); self.resetsAt = resetsAt
    }
}

public struct Usage: Sendable {
    public let plan: String
    public let windows: [UsageWindow]
    public let fetchedAt: Date

    public init(plan: String, windows: [UsageWindow], fetchedAt: Date = .now) {
        self.plan = plan; self.windows = windows; self.fetchedAt = fetchedAt
    }

    public static func decode(_ data: Data, now: Date = .now) throws -> Usage {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw FetchError.invalidResponse }
        var windows: [UsageWindow] = []
        func append(_ limit: [String: Any], prefix: String = "") {
            for key in ["primary_window", "secondary_window"] {
                guard let value = limit[key] as? [String: Any], let used = value["used_percent"] as? Double, used.isFinite else { continue }
                let seconds = value["limit_window_seconds"] as? Double ?? 0
                let label = seconds == 18000 ? "5 часов" : seconds == 604800 ? "Неделя" : seconds >= 86400 ? "\(Int(seconds / 86400)) дней" : seconds > 0 ? "\(Int(seconds / 3600)) ч" : (key == "primary_window" ? "Сессия" : "Период")
                let reset = (value["reset_at"] as? Double).map { Date(timeIntervalSince1970: $0) }
                    ?? (value["reset_after_seconds"] as? Double).map { now.addingTimeInterval($0) }
                windows.append(UsageWindow(title: prefix + label, used: used, resetsAt: reset))
            }
        }
        if let limit = root["rate_limit"] as? [String: Any] { append(limit) }
        if let extra = root["additional_rate_limits"] as? [[String: Any]] {
            for item in extra {
                if let limit = item["rate_limit"] as? [String: Any] {
                    append(limit, prefix: (item["limit_name"] as? String ?? "Модель") + " · ")
                }
            }
        }
        guard !windows.isEmpty else { throw FetchError.noWindows }
        return Usage(plan: root["plan_type"] as? String ?? "ChatGPT", windows: windows, fetchedAt: now)
    }
}

public enum FetchError: Error, LocalizedError, Sendable {
    case signIn, forbidden, throttled, server(Int), invalidResponse, noWindows
    public var errorDescription: String? {
        switch self {
        case .signIn: "Войди заново в Codex или OpenCode"
        case .forbidden: "Сервис не разрешил чтение лимитов"
        case .throttled: "Слишком частые запросы. Попробуем позже"
        case .server(let code): "Сервис временно недоступен (\(code))"
        case .invalidResponse: "Не удалось прочитать ответ сервиса"
        case .noWindows: "Сервис не вернул лимиты подписки"
        }
    }
}
