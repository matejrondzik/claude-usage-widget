import Foundation
import Security
import WidgetKit

/// Číta OAuth token Claude Code z Keychainu (resp. zo súboru ~/.claude/.credentials.json)
/// a sťahuje usage z https://api.anthropic.com/api/oauth/usage.
@MainActor
final class UsageFetcher: ObservableObject {
    @Published var snapshot: UsageSnapshot = SharedStore.load() ?? .empty
    @Published var isRefreshing = false

    private var timer: Timer?
    private static let refreshInterval: TimeInterval = 120

    func start() {
        Task { await refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { _ in
            Task { @MainActor in await self.refresh() }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        var snap = UsageSnapshot(fetchedAt: Date(), session: nil, week: nil, weekOpus: nil, error: nil)

        do {
            let token = try Self.readAccessToken()
            let usage = try await Self.fetchUsage(token: token)
            snap.session = usage.window("five_hour")
            snap.week = usage.window("seven_day")
            snap.weekOpus = usage.window("seven_day_opus")
        } catch {
            // Pri chybe si necháme posledné známe hodnoty, len doplníme popis chyby.
            let previous = snapshot
            snap.session = previous.session
            snap.week = previous.week
            snap.weekOpus = previous.weekOpus
            snap.error = (error as? FetchError)?.message ?? error.localizedDescription
        }

        snapshot = snap
        SharedStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Token

    struct FetchError: Error {
        let message: String
    }

    static func readAccessToken() throws -> String {
        if let data = keychainCredentials() ?? fileCredentials() {
            guard
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let oauth = json["claudeAiOauth"] as? [String: Any],
                let token = oauth["accessToken"] as? String, !token.isEmpty
            else {
                throw FetchError(message: "Credentials sa nepodarilo rozparsovať")
            }
            if let expiresAt = oauth["expiresAt"] as? Double,
               Date(timeIntervalSince1970: expiresAt / 1000) < Date() {
                // Token je po expirácii – skúsime ho aj tak, server rozhodne.
                NSLog("ClaudeUsage: access token je pravdepodobne expirovaný")
            }
            return token
        }
        throw FetchError(message: "Claude Code credentials sa nenašli (Keychain ani ~/.claude/.credentials.json)")
    }

    private static func keychainCredentials() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Code-credentials",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else {
            NSLog("ClaudeUsage: keychain status \(status)")
            return nil
        }
        return result as? Data
    }

    private static func fileCredentials() -> Data? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/.credentials.json")
        return try? Data(contentsOf: url)
    }

    // MARK: - API

    struct UsageResponse {
        let raw: [String: Any]

        func window(_ key: String) -> UsageWindow? {
            guard let obj = raw[key] as? [String: Any] else { return nil }
            guard let utilization = (obj["utilization"] as? NSNumber)?.doubleValue else { return nil }
            var resetsAt: Date?
            if let str = obj["resets_at"] as? String {
                let iso = ISO8601DateFormatter()
                iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                resetsAt = iso.date(from: str)
                    ?? ISO8601DateFormatter().date(from: str)
            }
            return UsageWindow(percent: utilization, resetsAt: resetsAt)
        }
    }

    static func fetchUsage(token: String) async throws -> UsageResponse {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("claude-code/2.0.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw FetchError(message: "Neplatná odpoveď servera")
        }
        guard http.statusCode == 200 else {
            if http.statusCode == 401 {
                throw FetchError(message: "Token expiroval – spusti Claude Code, nech sa obnoví")
            }
            throw FetchError(message: "API vrátilo HTTP \(http.statusCode)")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw FetchError(message: "Odpoveď API sa nedá rozparsovať")
        }
        return UsageResponse(raw: json)
    }
}
