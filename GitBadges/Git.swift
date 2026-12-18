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
