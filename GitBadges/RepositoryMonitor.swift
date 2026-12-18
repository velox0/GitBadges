import Foundation
import CoreServices
import FinderSync

/// Events are delivered on the main queue. One stream covers each entire working tree.
private final class FileWatch {
    private var stream: FSEventStreamRef?
    let changed: () -> Void

    init(root: String, changed: @escaping () -> Void) {
        self.changed = changed
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                           retain: nil, release: nil, copyDescription: nil)
        let flags = kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagFileEvents
        stream = FSEventStreamCreate(nil, { _, context, _, _, _, _ in
            guard let context else { return }
            Unmanaged<FileWatch>.fromOpaque(context).takeUnretainedValue().changed()
        }, &context, [root] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
        0.45, FSEventStreamCreateFlags(flags))
        if let stream {
            FSEventStreamSetDispatchQueue(stream, .main)
            FSEventStreamStart(stream)
        }
    }

    deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}

@MainActor
final class RepositoryMonitor: ObservableObject {
    @Published private(set) var paths: [String]
    @Published private(set) var statuses: [String: RepositoryStatus] = [:]
    @Published private(set) var errors: [String: String] = [:]
    @Published private(set) var enabled = FIFinderSyncController.isExtensionEnabled
    @Published private(set) var scanning = Set<String>()
    @Published private(set) var lastUpdate: Date?
    @Published private(set) var discovery: Task<Git.Discovery, Error>?
    private let gitQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.velox0.gitbadges.status"
        queue.qualityOfService = .utility
        queue.maxConcurrentOperationCount = 4
        return queue
    }()
    @Published var message: String?

    private var watches = [String: FileWatch]()
    private var pending = Set<String>()
    private var fallback: Timer?
    private var published: [String: RepositoryStatus]?
    private let writer = DispatchQueue(label: "com.velox0.gitbadges.writer", qos: .utility)

    init() {
        paths = UserDefaults.standard.stringArray(forKey: "repositories") ?? []
        for path in paths { watch(path) }
        if paths.isEmpty { publish() }
        // Catch missed events, reconnected volumes and external worktree indexes.
        fallback = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func add(_ folder: URL) async {
        do {
            let path = try await Task.detached { try Git.root(of: folder).path }.value
            guard !paths.contains(path) else {
                message = "This repository is already in your list."
                return
            }
            paths.append(path)
            UserDefaults.standard.set(paths, forKey: "repositories")
            watch(path)
        } catch { message = error.localizedDescription }
    }

    func addRecursively(_ folder: URL) async {
        guard discovery == nil else { return }
        let task = Task.detached(priority: .utility) { try Git.discover(in: folder) }
        discovery = task
        defer { discovery = nil }
        do {
            let result = try await task.value
            guard !task.isCancelled else { return }
            let known = Set(paths)
            let additions = result.paths.filter { !known.contains($0) }
            paths.append(contentsOf: additions)
            UserDefaults.standard.set(paths, forKey: "repositories")
            for path in additions { watch(path) }
            var summary: String
            if result.paths.isEmpty {
                summary = "No Git working trees found in \(folder.lastPathComponent)."
            } else if additions.isEmpty {
                summary = "All repositories found are already in your list."
            } else {
                summary = additions.count == 1 ? "Added one repository." : "Added \(additions.count) repositories."
            }
            if result.skipped > 0 {
                summary += " Skipped \(result.skipped) inaccessible or invalid locations."
            }
            message = summary
        } catch is CancellationError {
            return
        } catch { message = error.localizedDescription }
    }

    func remove(_ path: String) {
        paths.removeAll { $0 == path }
        watches[path] = nil
        statuses[path] = nil
        errors[path] = nil
        pending.remove(path)
        UserDefaults.standard.set(paths, forKey: "repositories")
        publish()
    }

    func checkExtension() { enabled = FIFinderSyncController.isExtensionEnabled }

    func refresh() {
        checkExtension()
        for path in paths { scan(path) }
    }

    private func watch(_ path: String) {
        watches[path] = FileWatch(root: path) { [weak self] in self?.scan(path) }
        scan(path)
    }

    private func scan(_ path: String) {
        guard watches[path] != nil else { return }
        guard scanning.insert(path).inserted else {
            pending.insert(path)
            return
        }
        Task {
            let result: Result<RepositoryStatus, Error> = await withCheckedContinuation { continuation in
                gitQueue.addOperation {
                    continuation.resume(returning: Result {
                        try Git.status(at: URL(fileURLWithPath: path, isDirectory: true))
                    })
                }
            }
            scanning.remove(path)
            guard watches[path] != nil else { return }
            switch result {
            case .success(let status):
                statuses[path] = status
                errors[path] = nil
            case .failure(let error):
                statuses[path] = RepositoryStatus()
                errors[path] = error.localizedDescription
            }
            lastUpdate = Date()
            publish()
            if pending.remove(path) != nil { scan(path) }
        }
    }

    private func publish() {
        let snapshot = statuses
        guard published != snapshot else { return }
        published = snapshot
        writer.async { [weak self] in
            do { try Store.save(snapshot) }
            catch {
                let detail = error.localizedDescription
                DispatchQueue.main.async { [weak self] in
                    self?.published = nil
                    self?.message = "Couldn’t update Finder. " + detail
                }
            }
        }
    }
}
