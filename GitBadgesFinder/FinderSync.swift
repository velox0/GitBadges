import Cocoa
import FinderSync
import OSLog

final class FinderSync: FIFinderSync {
    private let controller = FIFinderSyncController.default()
    private var index = BadgeIndex([:])
    private var appearance = BadgeAppearance.current
    private var appearanceTimer: Timer?
    private var revision = 0
    private var registered = Set<FileBadge>()
    private var requested: [URL: String] = [:]
    private let reader = DispatchQueue(label: "com.velox0.gitbadges.reader", qos: .userInitiated)
    private var changes: DispatchSourceFileSystemObject?
    private let log = Logger(subsystem: "com.velox0.gitbadges", category: "Finder")

    override init() {
        super.init()
        for badge in Badge.allCases {
            _ = register(FileBadge(working: badge))
        }
        controller.directoryURLs = []
        observeCache()
        reload()
        // A change to the icon style can leave the window appearance unchanged.
        // Finder caches raster images by identifier, so refresh visible items too.
        appearanceTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.refreshAppearance()
        }
        appearanceTimer?.tolerance = 1
    }

    private func refreshAppearance() {
        let next = BadgeAppearance.current
        guard next != appearance else { return }
        appearance = next
        revision += 1
        registered.removeAll()
        apply(index, roots: controller.directoryURLs ?? [])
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

    deinit {
        appearanceTimer?.invalidate()
        changes?.cancel()
    }

    private func reload() {
        // Keep decoding and folder aggregation off Finder's callback queue.
        reader.async { [weak self] in
            do {
                let snapshot = try Store.load()
                let index = BadgeIndex(snapshot)
                let roots = Set(index.roots.map { URL(fileURLWithPath: $0, isDirectory: true) })
                DispatchQueue.main.async { [weak self] in self?.apply(index, roots: roots) }
            } catch {
                self?.log.error("Cannot read GitBadges cache: \(error.localizedDescription)")
            }
        }
    }

    // Only register combinations that occur, once per appearance.
    private func register(_ badge: FileBadge?) -> String {
        guard let badge else { return "" }
        let identifier = "v2-\(revision)-" + badge.identifier
        if registered.insert(badge).inserted {
            controller.setBadgeImage(badge.image(for: appearance), label: badge.label, forBadgeIdentifier: identifier)
        }
        return identifier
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
