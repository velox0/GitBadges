import Cocoa
import FinderSync
import OSLog

final class FinderSync: FIFinderSync {
    private let controller = FIFinderSyncController.default()
    private var index = BadgeIndex([:])
    private var registered = Set<FileBadge>()
    private var requested: [URL: String] = [:]
    private let reader = DispatchQueue(label: "dev.ayush.GitBadges.reader", qos: .userInitiated)
    private var changes: DispatchSourceFileSystemObject?
    private let log = Logger(subsystem: "dev.ayush.GitBadges", category: "Finder")

    override init() {
        super.init()
        for badge in Badge.allCases {
            _ = register(FileBadge(working: badge))
        }
        controller.directoryURLs = []
        observeCache()
        reload()
    }

    // Watch the directory because the app replaces the snapshot atomically.
    private func observeCache() {
        guard let folder = Store.location?.deletingLastPathComponent() else { return }
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else {
            // Finder can launch before the app has created its first snapshot.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                self?.observeCache()
                self?.reload()
            }
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in self?.reload() }
        source.setCancelHandler { close(fd) }
        source.resume()
        changes = source
    }

    deinit { changes?.cancel() }

    private func reload() {
        // Keep decoding and folder aggregation off Finder's callback queue.
        reader.async { [weak self] in
            do {
                let snapshot = try Store.load()
                let roots = Set(snapshot.keys.map { URL(fileURLWithPath: $0, isDirectory: true) })
                let index = BadgeIndex(snapshot)
                DispatchQueue.main.async { [weak self] in self?.apply(index, roots: roots) }
            } catch {
                self?.log.error("Cannot read GitBadges cache: \(error.localizedDescription)")
            }
        }
    }

    // Only register combinations that occur, once per Finder process.
    private func register(_ badge: FileBadge?) -> String {
        guard let badge else { return "" }
        if registered.insert(badge).inserted {
            controller.setBadgeImage(badge.image, label: badge.label, forBadgeIdentifier: badge.identifier)
        }
        return badge.identifier
    }

    private func apply(_ next: BadgeIndex, roots: Set<URL>) {
        index = next
        for url in Array(requested.keys) {
            let identifier = register(index.badge(for: url.path))
            if requested[url] != identifier {
                controller.setBadgeIdentifier(identifier, for: url)
                requested[url] = identifier
            }
        }
        if roots != controller.directoryURLs {
            requested = requested.filter { entry in
                roots.contains { $0.path == "/" || entry.key.path.hasPrefix($0.path + "/") }
            }
            controller.directoryURLs = roots
        }
    }

    override func requestBadgeIdentifier(for url: URL) {
        let identifier = register(index.badge(for: url.path))
        requested[url] = identifier
        controller.setBadgeIdentifier(identifier, for: url)
    }

    override func endObservingDirectory(at url: URL) {
        requested = requested.filter { $0.key.deletingLastPathComponent().path != url.path }
    }
}
