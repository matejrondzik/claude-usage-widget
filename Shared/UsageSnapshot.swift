import Foundation

/// Jedno merané okno (session / weekly / opus...)
struct UsageWindow: Codable, Hashable {
    var percent: Double
    var resetsAt: Date?
}

/// Snapshot usage dát zdieľaný medzi appkou a widgetom cez JSON súbor.
struct UsageSnapshot: Codable {
    var fetchedAt: Date
    var session: UsageWindow?      // 5-hodinové okno
    var week: UsageWindow?         // 7-dňové okno (všetky modely)
    var weekOpus: UsageWindow?     // 7-dňové okno pre Opus
    var error: String?

    static var empty: UsageSnapshot {
        UsageSnapshot(fetchedAt: .distantPast, session: nil, week: nil, weekOpus: nil, error: nil)
    }
}

enum SharedStore {
    /// Reálny domovský adresár používateľa — v sandboxe (widget) by štandardné API
    /// vrátilo cestu do kontajnera, preto ideme cez getpwuid.
    private static var realHome: String {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return String(cString: dir)
        }
        return NSHomeDirectory()
    }

    static var directory: URL {
        URL(fileURLWithPath: realHome, isDirectory: true)
            .appendingPathComponent("Library/Application Support/ClaudeUsageWidget", isDirectory: true)
    }

    static var fileURL: URL {
        directory.appendingPathComponent("usage.json")
    }

    static func save(_ snapshot: UsageSnapshot) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("ClaudeUsage: zápis snapshotu zlyhal: \(error)")
        }
    }

    static func load() -> UsageSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(UsageSnapshot.self, from: data)
    }
}
