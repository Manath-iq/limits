import Foundation

public struct Discovery: Sendable {
    public let accounts: [Account]
    public let warnings: [String]

    public static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser, environment: [String: String] = ProcessInfo.processInfo.environment) -> Discovery {
        var accounts: [Account] = []
        var warnings: [String] = []
        func read(_ url: URL) -> [String: Any]? {
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            do {
                let data = try Data(contentsOf: url)
                guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw FetchError.invalidResponse }
                return root
            } catch { warnings.append("Не удалось прочитать \(url.lastPathComponent)"); return nil }
        }
        func add(token: String?, accountID: String?, email: String?, source: String, enabled: Bool = true) {
            guard let token, !token.isEmpty else { return }
            let claims = jwtClaims(token)
            let auth = claims["https://api.openai.com/auth"] as? [String: Any] ?? [:]
            let profile = claims["https://api.openai.com/profile"] as? [String: Any] ?? [:]
            let aid = accountID ?? auth["chatgpt_account_id"] as? String
            let user = auth["chatgpt_user_id"] as? String ?? claims["sub"] as? String ?? ""
            let mail = email ?? profile["email"] as? String ?? claims["email"] as? String ?? "Аккаунт ChatGPT"
            let id = (aid ?? mail) + ":" + user
            if let i = accounts.firstIndex(where: { $0.id == id }) {
                if !accounts[i].sources.contains(source) { accounts[i].sources.append(source) }
                // Prefer the token with the later expiration; never rotate another app's tokens.
                let oldExpiry = jwtClaims(accounts[i].token)["exp"] as? Double ?? 0
                let newExpiry = claims["exp"] as? Double ?? 0
                if newExpiry > oldExpiry { accounts[i].token = token }
                return
            }
            accounts.append(Account(id: id, title: "Codex", subtitle: mail, sources: [source], token: token, accountID: aid, enabled: enabled))
        }
        let codexHome = environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) } ?? home.appendingPathComponent(".codex")
        if let root = read(codexHome.appendingPathComponent("auth.json")), let tokens = root["tokens"] as? [String: Any] {
            let identity = (tokens["id_token"] as? String).map(jwtClaims) ?? [:]
            add(token: tokens["access_token"] as? String, accountID: tokens["account_id"] as? String, email: identity["email"] as? String, source: "Codex")
        }
        let pluginPaths = [".opencode/oc-codex-multi-auth-accounts.json", ".config/opencode/openai-codex-accounts.json"]
        for path in pluginPaths {
            if let root = read(home.appendingPathComponent(path)), let list = root["accounts"] as? [[String: Any]] {
                for item in list where item["enabled"] as? Bool != false {
                    add(token: item["accessToken"] as? String, accountID: item["accountId"] as? String, email: item["email"] as? String, source: "OpenCode")
                }
            }
        }
        let dataHome = environment["XDG_DATA_HOME"].map { URL(fileURLWithPath: $0) } ?? home.appendingPathComponent(".local/share")
        if let root = read(dataHome.appendingPathComponent("opencode/auth.json")), let openai = root["openai"] as? [String: Any] {
            add(token: openai["access"] as? String, accountID: openai["accountId"] as? String, email: nil, source: "OpenCode")
        }
        return Discovery(accounts: accounts, warnings: warnings)
    }
}

func jwtClaims(_ token: String) -> [String: Any] {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count >= 2 else { return [:] }
    var raw = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    raw += String(repeating: "=", count: (4 - raw.count % 4) % 4)
    guard let data = Data(base64Encoded: raw), let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
    return claims
}
