# GitBadges

See local Git changes directly in Finder. GitBadges runs in the menu bar on macOS 14 and later, on Apple silicon and Intel Macs.

[Download the macOS preview](https://gitbadges.velox0.com/downloads/GitBadges.dmg) · [SHA-256 checksum](https://gitbadges.velox0.com/downloads/GitBadges.dmg.sha256) · [Try the interactive demo](https://gitbadges.velox0.com/#preview)

![Finder icon view showing a staged rename with further edits, untracked Swift source, an ignored build directory, staged and unstaged edits, and an added-and-edited file](docs/screenshots/finder-icons.svg)

## Get started

The preview is ad hoc signed and has not been notarized by Apple. macOS may block it from opening. Install Git through Xcode or the Command Line Tools.

1. Open the DMG and drag GitBadges into Applications.
2. Open GitBadges and click the extension status under its name to enable the Finder extension in System Settings.
3. Click **Add Repository** (⌘O), then select a trusted working tree or a subfolder. GitBadges resolves its Git root and remembers it. Use the arrow beside the repository to open it in Finder. The row menu can stop monitoring a repository without touching its files.

Use **Add Folder…** (⇧⌘O) to search a trusted parent folder recursively. This one-time scan adds the selected folder if it is a repository and finds nested repositories, worktrees and checked-out submodules. It skips duplicate entries, symlinked folders, package contents and Git metadata. Cancel before it finishes to leave the list unchanged. Scan again to import new repositories later.

GitBadges runs in the menu bar without a Dock icon. Close its window to keep updating badges in the background. Use the connected-points menu bar icon to reopen GitBadges, add a repository, refresh status or quit. Quitting stops scans and Finder may still display the last snapshot. Reopen the app to resume. Use ⌘R to refresh manually.

## Reading the badges

![Finder list view of the GitBadges repository showing an expanded source folder, file badges and folder summaries](docs/screenshots/finder-list.svg)

Both screenshots show a disposable copy of this repository. In the example, `App.swift` was renamed and edited (`RM`), `Settings.swift` was staged as a new file and edited again (`AM`), and Git ignores `build` (−).

An underline marks a staged change. When both columns have changes, the left letter is staged and the right letter describes the working tree. The two letters share Finder’s single badge slot. The tiles follow the macOS appearance. When the system reports a Tinted icon style, they use the system accent color. The letters and underline retain their meaning in monochrome.

| Badge | Meaning |
| --- | --- |
| M | Modified |
| A | Added |
| ? | Untracked |
| R | Renamed |
| C | Copied |
| D | Deleted. A missing file can only be represented by its enclosing folder or the change count. |
| T | File type changed |
| U | Merge conflict |
| − | Ignored. This also applies to descendants of ignored folders. |
| AM | Added to the index, then edited |
| MM | Staged edits plus further unstaged edits |
| RM | Renamed in the index, then edited |

Clean items have no badge. Folder badges summarize the highest-priority change in each column, which can come from different files. Conflicts take precedence over other changes. Ignored files do not affect parent folders or change counts. Each changed path counts once.

## Running from Xcode

Open GitBadges.xcodeproj, select the **GitBadges** scheme and **My Mac**, and press ⌘R. Use ⌘U to run the tests, including a disposable Git working tree. If building under another account, choose the same development team for all three targets. Both the entitlements and the shared container name use the Xcode development team setting. This is a local development build.

## Implementation

The host app runs /usr/bin/git and needs Xcode or the Command Line Tools. It watches each selected working tree with FSEvents and performs a fallback refresh every minute. Each scan uses the following command with optional Git locks disabled.

```sh
git status --porcelain=v1 -z --untracked-files=all --ignored=matching
```

The Xcode build writes an atomic snapshot of repository paths and status codes to its local App Group. The ad hoc preview uses `~/Library/Application Support/GitBadges/` instead, with read-only access for the extension. The sandboxed Finder Sync extension loads the cache off the main queue, indexes folder changes and looks up visible paths in memory. It never starts Git. When two monitored trees overlap, the closest registered root wins.

## Distribution

**Build macOS DMG** runs on native changes to `main` and on manual dispatch. It runs the tests, builds both architectures, checks the ad hoc signatures, and verifies the disk image. The `GitBadges-macOS` artifact contains the DMG and SHA-256 checksum. Builds from `main` also create a private release so future site deploys can reuse the files after the Actions artifact expires.

To reproduce the preview on a Mac with Xcode, run `distribution/package.sh /tmp/GitBadges-dist`.

## Website

The [GitBadges site](https://gitbadges.velox0.com) includes an interactive sample repository. Run `npm ci`, `npm test` and `npm start` from `website/` with Node.js 24. The Fastify preview listens on 127.0.0.1 port 4173.

The GitBadges website workflow checks pull requests and publishes `website/public/` to Cloudflare Pages on website changes to main and after a successful DMG build. It can also be run manually on main. Set CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN in GitHub Actions secrets, granting Pages Edit for the hosting account. The workflow provisions the Direct Upload project and registers the custom hostname. DNS must point gitbadges.velox0.com at the project's pages.dev address. Every production deploy downloads the latest private release and checks its checksum before publishing the DMG and checksum under `/downloads/`. The repository stays private. To test the binaries locally, run `gh release download --pattern 'GitBadges.dmg*' --dir website/public/downloads` from the repository root.
