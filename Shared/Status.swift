import Foundation

enum Badge: String, Codable, CaseIterable {
    case modified = "M", added = "A", untracked = "?"
    case renamed = "R", copied = "C", deleted = "D"
    case typeChanged = "T", conflict = "U", ignored = "−"

    var label: String {
        switch self {
        case .modified: "Modified"
        case .added: "Added"
        case .untracked: "Untracked"
        case .renamed: "Renamed"
        case .copied: "Copied"
        case .deleted: "Deleted"
        case .typeChanged: "Type changed"
        case .conflict: "Conflict"
        case .ignored: "Ignored"
        }
    }

    var priority: Int {
        switch self {
        case .conflict: 8
        case .deleted: 7
        case .modified: 6
        case .typeChanged: 5
        case .renamed: 4
        case .copied: 3
        case .added: 2
        case .untracked: 1
        case .ignored: 0
        }
    }
}

/// Finder has one badge slot. Preserve Git's two columns in one display value.
/// Conflict codes describe a merge state, not two independent changes.
struct FileBadge: Hashable, Codable {
    let staged: Badge?
    let working: Badge?

    init(staged: Badge? = nil, working: Badge? = nil) {
        self.staged = staged
        self.working = working
    }

    init?(xy: String) {
        switch xy {
        case "!!": self.init(working: .ignored)
        case "??": self.init(working: .untracked)
        case "DD", "AU", "UD", "UA", "DU", "AA", "UU": self.init(working: .conflict)
        default:
            guard xy.count == 2 else { return nil }
            let x = Badge(rawValue: String(xy.prefix(1)))
            let y = Badge(rawValue: String(xy.suffix(1)))
            guard x != nil || y != nil else { return nil }
            self.init(staged: x, working: y)
        }
    }

    static let ignored = FileBadge(working: .ignored)
    var identifier: String { "s" + (staged?.rawValue ?? "") + "w" + (working?.rawValue ?? "") }

    var label: String {
        guard let staged else { return working?.label ?? "" }
        let first = staged.label + " and staged"
        guard let working else { return first }
        return first + ", then " + working.label.lowercased() + " in the working tree"
    }

    /// A folder summarizes each column independently. This also preserves both
    /// records when Git reports a staged deletion plus a new file at that path.
    func combining(_ other: FileBadge) -> FileBadge {
        if working == .conflict || other.working == .conflict { return FileBadge(working: .conflict) }
        func higher(_ a: Badge?, _ b: Badge?) -> Badge? {
            (a?.priority ?? -1) >= (b?.priority ?? -1) ? a : b
        }
        return FileBadge(staged: higher(staged, other.staged), working: higher(working, other.working))
    }
}

struct RepositoryStatus: Codable, Equatable {
    private(set) var files: [String: FileBadge] = [:]
    private(set) var ignoredFolders = Set<String>()
    private(set) var changeCount = 0

    /// Porcelain v1 -z stores XY, one space, then the unquoted pathname.
    /// For renames/copies the destination comes first, followed by the old path.
    init(porcelain: Data = Data()) {
        var fields = porcelain.split(separator: 0).makeIterator()
        while let field = fields.next() {
            guard field.count > 3, field[field.startIndex + 2] == 32 else { continue }
            let xy = String(decoding: field.prefix(2), as: UTF8.self)
            if xy.contains("R") || xy.contains("C") { _ = fields.next() }
            guard let badge = FileBadge(xy: xy),
                  var path = String(data: field.dropFirst(3), encoding: .utf8) else { continue }
            if path.hasSuffix("/") {
                path.removeLast()
                if badge == .ignored { ignoredFolders.insert(path) }
            }
            files[path] = files[path]?.combining(badge) ?? badge
        }
        changeCount = files.values.filter { $0 != .ignored }.count
    }

    /// Ignored children never make an otherwise clean parent appear changed.
    var indexed: [String: FileBadge] {
        var result = files
        for (path, badge) in files where badge != .ignored {
            var parent = path[...]
            while let slash = parent.lastIndex(of: "/") {
                parent = parent[..<slash]
                let key = String(parent)
                let merged = result[key]?.combining(badge) ?? badge
                if result[key] == merged { break }
                result[key] = merged
            }
        }
        return result
    }
}

/// A repository marker belongs to Finder, never to Git's status columns.
enum FinderBadge: Hashable {
    case repository
    case status(FileBadge)

    var identifier: String {
        switch self {
        case .repository: "repository"
        case .status(let badge): badge.identifier
        }
    }

    var label: String {
        switch self {
        case .repository: "Git repository"
        case .status(let badge): badge.label
        }
    }
}

struct BadgeIndex {
    private struct Tree {
        let entries: [String: FileBadge]
        let ignoredFolders: Set<String>

        func lookup(_ relative: String) -> FileBadge? {
            if let direct = entries[relative] { return direct }
            guard !ignoredFolders.isEmpty else { return nil }
            var parent = relative[...]
            while let slash = parent.lastIndex(of: "/") {
                parent = parent[..<slash]
                if ignoredFolders.contains(String(parent)) { return .ignored }
            }
            return nil
        }
    }

    private let trees: [String: Tree]

    // Finder requests badges for items inside a monitored directory. Include
    // each root's parent so Finder can badge the folder before it is opened.
    let finderDirectories: Set<URL>

    init(_ repositories: [String: RepositoryStatus]) {
        var indexed = repositories.mapValues { Tree(entries: $0.indexed, ignoredFolders: $0.ignoredFolders) }
        // Foundation can shorten /private/tmp to /tmp. Finder supplies the
        // physical path, so register and match both spellings without I/O.
        for (path, tree) in indexed where path.hasPrefix("/tmp/") || path.hasPrefix("/var/") {
            indexed["/private" + path] = tree
        }
        trees = indexed
        finderDirectories = Set(indexed.keys.map {
            URL(fileURLWithPath: $0, isDirectory: true).deletingLastPathComponent()
        })
    }

    /// Walk ancestors to find the nearest registered root, even for nested repos.
    func lookup(_ path: String) -> (managed: Bool, badge: FinderBadge?) {
        if trees[path] != nil { return (true, .repository) }
        var parent = path[...]
        while let slash = parent.lastIndex(of: "/") {
            parent = parent[..<slash]
            if let tree = trees[parent.isEmpty ? "/" : String(parent)] {
                let status = tree.lookup(String(path[path.index(after: slash)...]))
                return (true, status.map(FinderBadge.status))
            }
        }
        return (false, nil)
    }
}
