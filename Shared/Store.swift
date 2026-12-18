import Foundation

enum Store {
    static var location: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "BadgeGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("status-v3.json")
    }

    static func save(_ statuses: [String: RepositoryStatus]) throws {
        guard let location else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(statuses).write(to: location, options: .atomic)
    }

    static func load() throws -> [String: RepositoryStatus] {
        guard let location else { throw CocoaError(.fileReadNoPermission) }
        return try JSONDecoder().decode([String: RepositoryStatus].self, from: Data(contentsOf: location))
    }
}
