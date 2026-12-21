# GitBadges

[![Latest GitBadges version](https://gitbadges.velox0.com/version.svg)](https://gitbadges.velox0.com/)

See local Git changes directly in Finder. GitBadges runs in the menu bar on macOS 14 and later, on Apple silicon and Intel Macs.

[Download for macOS](https://gitbadges.velox0.com/downloads/GitBadges.dmg) · [SHA-256 checksum](https://gitbadges.velox0.com/downloads/GitBadges.dmg.sha256) · [Try the interactive demo](https://gitbadges.velox0.com/#preview)

![Finder icon view showing a staged rename with further edits, untracked Swift source, an ignored build directory, staged and unstaged edits, and an added-and-edited file](docs/screenshots/finder-icons.svg)

## Get started

GitBadges requires Git, available through Xcode or the Command Line Tools. Apple hasn’t notarized this build, so macOS may block it from opening.

1. Open the DMG and drag GitBadges into Applications.
2. Open GitBadges and click **Check Setup**. If the Finder extension is disabled, click **Settings…** and turn on GitBadges.
3. Click **Add Repository** (⌘O), then select a trusted working tree or a subfolder. GitBadges resolves its Git root and remembers it. Use the arrow beside the repository to open it in Finder. The row menu can stop monitoring a repository without touching its files.

Use **Add Folder…** (⇧⌘O) to search a trusted parent folder recursively. This one-time scan adds the selected folder if it is a repository and finds nested repositories, worktrees and checked-out submodules. It skips duplicate entries, symlinked folders, package contents and Git metadata. Cancel before it finishes to leave the list unchanged. Scan again to import new repositories later.

## Menu bar

GitBadges runs in the menu bar without a Dock icon. Close its window to keep updating badges in the background. Use the connected-points menu bar icon to reopen GitBadges, add a repository, refresh status or quit. Quitting stops scans and Finder may still display the last snapshot. Reopen the app to resume. Use ⌘R to refresh manually.

- **Check Setup…** shows the installed Git version, Finder extension status and any problems with the last refresh. Click **Run Again** to retest.
- Turn on **Launch at Login** in Check Setup to start GitBadges automatically when you sign in.
- **About GitBadges** shows the installed version and build number.

## Reading the badges

![Finder list view of the GitBadges repository showing an expanded source folder, file badges and folder summaries](docs/screenshots/finder-list.svg)

In the screenshot, `App.swift` was renamed and edited (`RM`), `Settings.swift` was staged as a new file and edited again (`AM`), and Git ignores `build` (−).

An underline marks a staged change. When both columns have changes, the left letter is staged and the right letter describes the working tree. Badges follow your Mac’s appearance. With Tinted icons, they use your accent color. The letters and underline keep the same meaning.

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

The Git icon marks each monitored repository’s root folder, even when the working tree is clean. Inside the repository, clean items have no badge. Folder badges summarize the highest-priority change in each column, which can come from different files. Conflicts take precedence over other changes. Ignored files do not affect parent folders or change counts. Each changed path counts once.
