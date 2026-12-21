import XCTest

final class GitBadgesTests: XCTestCase {
    func testSetupCanReadInstalledGitVersion() throws {
        XCTAssertTrue(try Git.version().first?.isNumber == true)
    }

    func testStatusColumns() {
        for (xy, expected) in [" M": Badge.modified, "M ": .modified, "A ": .added, "AM": .modified,
                               " D": .deleted, "AD": .deleted, "D ": .deleted, " T": .typeChanged,
                               "T ": .typeChanged, "R ": .renamed, "C ": .copied, "??": .untracked,
                               "!!": .ignored] {
            let pair = FileBadge(xy: xy)
            XCTAssertEqual(pair?.working ?? pair?.staged, expected, xy)
        }
        XCTAssertNil(FileBadge(xy: "  "))
        XCTAssertEqual(Badge.ignored.rawValue, "−")
    }

    func testUnmergedStates() {
        for xy in ["DD", "AU", "UD", "UA", "DU", "AA", "UU"] {
            XCTAssertEqual(FileBadge(xy: xy)?.working, .conflict, xy)
        }
    }

    func testZeroTerminatedPathsAndRenames() {
        let data = Data("R  new name\0 M old\0C  copy\0?? original\0??  a\nb\t雪\0".utf8)
        let status = RepositoryStatus(porcelain: data)
        XCTAssertEqual(status.files, ["new name": FileBadge(staged: .renamed), "copy": FileBadge(staged: .copied),
                                      " a\nb\t雪": FileBadge(working: .untracked)])
        XCTAssertEqual(status.changeCount, 3)
    }

    func testIgnoredOnlyAndMixedFolders() throws {
        let status = RepositoryStatus(porcelain: Data("!! build/\0!! logs/file.log\0!! other/ignored\0 M other/m\0".utf8))
        let cache = try JSONEncoder().encode(["/repo": status])
        let index = BadgeIndex(try JSONDecoder().decode([String: RepositoryStatus].self, from: cache))
        XCTAssertEqual(status.changeCount, 1)
        XCTAssertEqual(index.lookup("/repo/build").badge, .status(.ignored))
        XCTAssertEqual(index.lookup("/repo/build/cache/deep.txt").badge, .status(.ignored))
        XCTAssertNil(index.lookup("/repo/build-old/file").badge)
        XCTAssertEqual(index.lookup("/repo/logs/file.log").badge, .status(.ignored))
        XCTAssertNil(index.lookup("/repo/logs").badge)
        XCTAssertEqual(index.lookup("/repo/other").badge, .status(FileBadge(working: .modified)))
    }

    func testRepositoryFoldersInFinder() {
        let clean = RepositoryStatus()
        let dirty = RepositoryStatus(porcelain: Data(" M file\0".utf8))
        let index = BadgeIndex(["/projects/one": clean, "/projects/two": dirty])
        XCTAssertEqual(index.finderDirectories, [URL(fileURLWithPath: "/projects", isDirectory: true)])
        XCTAssertEqual(index.lookup("/projects/one").badge, .repository)
        XCTAssertEqual(index.lookup("/projects/two").badge, .repository)
        XCTAssertNil(index.lookup("/projects").badge)
        XCTAssertFalse(index.lookup("/projects/other").managed)
        XCTAssertFalse(index.lookup("/projects/other/file").managed)
        XCTAssertTrue(index.lookup("/projects/one/clean").managed)
        XCTAssertNil(index.lookup("/projects/one/clean").badge)
        XCTAssertEqual(index.lookup("/projects/two/file").badge, .status(FileBadge(working: .modified)))
        let removed = BadgeIndex(["/projects/one": clean])
        XCTAssertFalse(removed.lookup("/projects/two").managed)
        XCTAssertTrue(BadgeIndex([:]).finderDirectories.isEmpty)
    }

    func testNestedRootsAndPriority() {
        let parent = RepositoryStatus(porcelain: Data("?? src/b\0UU src/deep/a\0 M src/c\0!! nested/\0".utf8))
        let child = RepositoryStatus(porcelain: Data("A  item\0".utf8))
        let index = BadgeIndex(["/repo": parent, "/repo/nested": child])
        XCTAssertEqual(index.lookup("/repo/src").badge, .status(FileBadge(working: .conflict)))
        XCTAssertEqual(index.lookup("/repo/nested").badge, .repository)
        XCTAssertEqual(BadgeIndex(["/repo": parent]).lookup("/repo/nested").badge, .status(.ignored))
        XCTAssertEqual(index.lookup("/repo/nested/item").badge, .status(FileBadge(staged: .added)))
        XCTAssertNil(index.lookup("/repo/nested/clean").badge)
        XCTAssertNil(index.lookup("/repo-copy/src").badge)
        XCTAssertNil(BadgeIndex([:]).lookup("/repo/src").badge)
    }

    func testDualBadgesAndStaging() {
        let data = Data("AM new\0MM edited\0RM renamed\0old\0D  replaced\0?? replaced\0M  src/a\0 M src/b\0".utf8)
        let status = RepositoryStatus(porcelain: data)
        XCTAssertEqual(status.files["new"], FileBadge(staged: .added, working: .modified))
        XCTAssertEqual(status.files["edited"], FileBadge(staged: .modified, working: .modified))
        XCTAssertEqual(status.files["renamed"], FileBadge(staged: .renamed, working: .modified))
        XCTAssertEqual(status.files["replaced"], FileBadge(staged: .deleted, working: .untracked))
        XCTAssertNotEqual(status.files["src/a"]?.identifier, status.files["src/b"]?.identifier)
        XCTAssertEqual(status.indexed["src"], FileBadge(staged: .modified, working: .modified))
        XCTAssertEqual(status.changeCount, 6)
    }

    func testFinderTemporaryPaths() {
        let index = BadgeIndex(["/tmp/repo": RepositoryStatus(porcelain: Data("AM file\0".utf8))])
        XCTAssertTrue(index.finderDirectories.contains(URL(fileURLWithPath: "/private/tmp", isDirectory: true)))
        XCTAssertEqual(index.lookup("/private/tmp/repo").badge, .repository)
        XCTAssertEqual(index.lookup("/tmp/repo").badge, .repository)
        XCTAssertEqual(index.lookup("/private/tmp/repo/file").badge, .status(FileBadge(staged: .added, working: .modified)))
        XCTAssertEqual(index.lookup("/tmp/repo/file").badge, .status(FileBadge(staged: .added, working: .modified)))
        XCTAssertNil(index.lookup("/private/tmp/repo2/file").badge)
    }

    func testWorkingTreeWithRealGit() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        func run(_ args: String...) throws {
            let git = Process()
            git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            git.currentDirectoryURL = root
            git.arguments = args
            try git.run()
            git.waitUntilExit()
            XCTAssertEqual(git.terminationStatus, 0)
        }
        func write(_ name: String, _ contents: String) throws {
            try Data(contents.utf8).write(to: root.appendingPathComponent(name))
        }
        try run("init", "-q")
        let sub = root.appendingPathComponent("out", isDirectory: true)
        try fm.createDirectory(at: sub, withIntermediateDirectories: true)
        try write(".gitignore", "out/\n")
        try write("out/a", "ignored")
        try write("badge-test.txt", "hello")
        XCTAssertEqual(try Git.root(of: sub).path, root.resolvingSymlinksInPath().path)
        let initial = try Git.status(at: root)
        XCTAssertEqual(initial.files["out"], .ignored)
        XCTAssertEqual(initial.files["badge-test.txt"], FileBadge(working: .untracked))
        XCTAssertEqual(initial.changeCount, 2)
        try run("add", "--", "badge-test.txt")
        XCTAssertEqual(try Git.status(at: root).files["badge-test.txt"], FileBadge(staged: .added))
        try write("badge-test.txt", "changed")
        XCTAssertEqual(try Git.status(at: root).files["badge-test.txt"], FileBadge(staged: .added, working: .modified))
    }

    func testRecursiveDiscovery() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        func initialize(_ name: String, separate: Bool = false) throws -> URL {
            let path = base.appendingPathComponent(name, isDirectory: true)
            let git = Process()
            git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
            var args = ["init", "-q"]
            if separate { args.append("--separate-git-dir=" + base.appendingPathComponent("metadata").path) }
            git.arguments = args + [path.path]
            try git.run()
            git.waitUntilExit()
            XCTAssertEqual(git.terminationStatus, 0)
            return path.resolvingSymlinksInPath()
        }
        let parent = try initialize("projects/One")
        let nested = try initialize("projects/One/nested/two")
        let worktree = try initialize("projects/.hidden/other repo", separate: true)
        let outside = try initialize("outside")
        _ = try initialize("projects/One/.git/should-not-appear")
        let projects = base.appendingPathComponent("projects")
        try fm.createSymbolicLink(at: projects.appendingPathComponent("alias"), withDestinationURL: outside)
        try fm.createSymbolicLink(at: projects.appendingPathComponent("loop"), withDestinationURL: projects)
        let all = try Git.discover(in: projects)
        XCTAssertEqual(all.paths, [parent.path, nested.path, worktree.path].sorted())
        XCTAssertEqual(all.skipped, 0)
        XCTAssertEqual(try Git.discover(in: parent).paths, [parent.path, nested.path].sorted())
        let empty = projects.appendingPathComponent("One/nested/two/empty")
        try fm.createDirectory(at: empty, withIntermediateDirectories: true)
        XCTAssertTrue(try Git.discover(in: empty).paths.isEmpty)
    }
}
