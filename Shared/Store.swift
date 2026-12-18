import Foundation
#if GITBADGES_PREVIEW
import Darwin
#endif

enum Store {
    static var location: URL? {
        #if GITBADGES_PREVIEW
        // Ad hoc builds have no Apple team to authorize an App Group. Resolve
        // the same home directory inside and outside the extension sandbox.
        guard let home = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: home), isDirectory: true)
            .appendingPathComponent("Library/Application Support/GitBadges/status-v3.json")
        #else
        guard let group = Bundle.main.object(forInfoDictionaryKey: "BadgeGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("status-v3.json")
        #endif
    }

    static func save(_ statuses: [String: RepositoryStatus]) throws {
        guard let location else { throw CocoaError(.fileWriteNoPermission) }
        #if GITBADGES_PREVIEW
        try FileManager.default.createDirectory(at: location.deletingLastPathComponent(),
                                                withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        #endif
        try JSONEncoder().encode(statuses).write(to: location, options: .atomic)
    }

    static func load() throws -> [String: RepositoryStatus] {
        guard let location else { throw CocoaError(.fileReadNoPermission) }
        return try JSONDecoder().decode([String: RepositoryStatus].self, from: Data(contentsOf: location))
    }
}
