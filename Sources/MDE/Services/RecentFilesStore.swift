import Foundation

public struct RecentFileItem: Identifiable, Codable, Equatable {
    public var id: String { path }
    public let path: String
    public let name: String
    public let lastOpenedAt: Date

    public init(path: String, name: String, lastOpenedAt: Date = Date()) {
        self.path = path
        self.name = name
        self.lastOpenedAt = lastOpenedAt
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }

    public var displayDirectory: String {
        let dir = (path as NSString).deletingLastPathComponent
        let home = NSHomeDirectory()
        if dir == home {
            return "~"
        }
        if dir.hasPrefix(home + "/") {
            return "~" + dir.dropFirst(home.count)
        }
        return dir
    }

    public var existsOnDisk: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    public func formattedRelativeTime(reference: Date = Date()) -> String {
        let interval = max(0, reference.timeIntervalSince(lastOpenedAt))
        if interval < 60 {
            return "刚刚"
        } else if interval < 3600 {
            return "\(Int(interval / 60)) 分钟前"
        } else if interval < 86400 {
            return "\(Int(interval / 3600)) 小时前"
        }
        let cal = Calendar.current
        if cal.isDateInYesterday(lastOpenedAt) {
            return "昨天"
        }
        let fmt = DateFormatter()
        fmt.dateFormat = cal.isDate(lastOpenedAt, equalTo: reference, toGranularity: .year)
            ? "MM-dd"
            : "yyyy-MM-dd"
        return fmt.string(from: lastOpenedAt)
    }
}

@MainActor
public final class RecentFilesStore: ObservableObject {
    public static let shared = RecentFilesStore()
    private static let defaultsKey = "mde.recentFiles.v1"
    private static let maxEntries = 30

    @Published public private(set) var items: [RecentFileItem] = []

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        load()
    }

    public func record(_ url: URL) {
        let standardizedPath = url.standardizedFileURL.path
        let name = url.lastPathComponent
        guard !standardizedPath.isEmpty, !name.isEmpty else { return }

        items.removeAll { $0.path == standardizedPath }
        items.insert(RecentFileItem(path: standardizedPath, name: name, lastOpenedAt: Date()), at: 0)
        if items.count > Self.maxEntries {
            items = Array(items.prefix(Self.maxEntries))
        }
        persist()
    }

    public func remove(path: String) {
        items.removeAll { $0.path == path }
        persist()
    }

    public func clearAll() {
        items.removeAll()
        persist()
    }

    public func filtered(by query: String) -> [RecentFileItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.name.lowercased().contains(q) || $0.displayDirectory.lowercased().contains(q)
        }
    }

    private func load() {
        guard let data = userDefaults.data(forKey: Self.defaultsKey),
              let decoded = try? JSONDecoder().decode([RecentFileItem].self, from: data) else {
            items = []
            return
        }
        items = decoded
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            userDefaults.set(data, forKey: Self.defaultsKey)
        }
    }
}
