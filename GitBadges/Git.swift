import Foundation

enum Git {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private static func run(_ folder: URL, _ args: [String]) throws -> Data {
        let git = Process()
        git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        git.arguments = ["-C", folder.path] + args
        var environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        environment["GIT_OPTIONAL_LOCKS"] = "0"
        environment["GIT_TERMINAL_PROMPT"] = "0"
        git.environment = environment
        let output = Pipe()
        git.standardOutput = output
        git.standardError = FileHandle.nullDevice
        git.standardInput = FileHandle.nullDevice
        try git.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        git.waitUntilExit()
        guard git.terminationStatus == 0 else {
            throw Failure(message: "Git couldn’t read \(folder.lastPathComponent). Choose an accessible Git working tree.")
        }
        return data
    }

    static func version() throws -> String {
        let data = try run(URL(fileURLWithPath: "/"), ["--version"])
        let output = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard output.hasPrefix("git version ") else {
            throw Failure(message: "Git did not report a version.")
        }
        return String(output.dropFirst("git version ".count))
    }

    static func root(of folder: URL) throws -> URL {
        var data = try run(folder, ["rev-parse", "--show-toplevel"])
        if data.last == 10 { data.removeLast() }
        guard let path = String(data: data, encoding: .utf8), path.hasPrefix("/") else {
            throw Failure(message: "The repository path could not be read.")
        }
        return URL(fileURLWithPath: path, isDirectory: true).resolvingSymlinksInPath()
    }

    static func status(at root: URL) throws -> RepositoryStatus {
        guard FileManager.default.fileExists(atPath: root.appendingPathComponent(".git").path) else {
            throw Failure(message: "Repository unavailable. Check the folder or reconnect its drive.")
        }
        return RepositoryStatus(porcelain: try run(root, ["status", "--porcelain=v1", "-z", "--untracked-files=all", "--ignored=matching"]))
    }
}

extension Git {
    struct Discovery {
        let paths: [String]
        let skipped: Int
    }

    /// Scan the selected tree once. A .git file can mark a worktree or submodule.
    /// Never descend into Git metadata or follow directory links outside the tree.
    static func discover(in folder: URL) throws -> Discovery {
        var skipped = 0
        var roots = Set<String>()
        let start = folder.resolvingSymlinksInPath()
        guard start.lastPathComponent != ".git",
              let entries = FileManager.default.enumerator(
                at: start, includingPropertiesForKeys: [.isSymbolicLinkKey],
                options: [.skipsPackageDescendants],
                errorHandler: { _, _ in
                    skipped += 1
                    return true
                }
              ) else {
            throw Failure(message: "Choose an accessible project folder outside Git metadata.")
        }
        for case let item as URL in entries {
            try Task.checkCancellation()
            guard item.lastPathComponent == ".git" else { continue }
            entries.skipDescendants()
            let candidate = item.deletingLastPathComponent().resolvingSymlinksInPath()
            do {
                guard try item.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true,
                      try root(of: candidate).path == candidate.path else {
                    skipped += 1
                    continue
                }
                roots.insert(candidate.path)
            } catch { skipped += 1 }
        }
        return Discovery(paths: roots.sorted(), skipped: skipped)
    }
}
