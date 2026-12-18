# GitBadges

GitBadges shows local Git status in Finder on macOS 14 or later. Open GitBadges, click **Add Repository** (⌘O), then select a trusted working tree or a subfolder. The app resolves its Git root and remembers it. Use the arrow beside the repository to open it in Finder. The row menu can stop monitoring a repository without touching its files.

Use **Add Folder…** (⇧⌘O) to search a trusted parent folder recursively. This one-time scan adds the selected folder if it is a repository and finds nested repositories, worktrees and checked-out submodules. It skips duplicate entries, symlinked folders, package contents and Git metadata. Cancel before it finishes to leave the list unchanged. Scan again to import new repositories later.

GitBadges runs in the menu bar without a Dock icon. Close its window to keep updating badges in the background. Use the connected-points menu bar icon to reopen GitBadges, add a repository, refresh status or quit. Quitting stops scans and Finder may still display the last snapshot. Reopen the app to resume. Click the extension status under the app name to manage GitBadges in System Settings. Use ⌘R to refresh manually.

## Reading the badges

A green underline marks a staged change. When both columns have changes, the left letter is staged and the right letter describes the working tree. The two letters share Finder’s single badge slot.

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

The host atomically writes a snapshot of repository paths and status codes to its local App Group. The sandboxed Finder Sync extension loads the cache off the main queue, indexes folder changes and looks up visible paths in memory. It never starts Git. When two monitored trees overlap, the closest registered root wins.

The sibling GitBadges-Test repository contains examples, including added-and-edited.txt (AM), README.md (MM), staged.txt (A), badge-test.txt (?), Notes/changes.txt (M) and Build/Cache/ignored.txt (−). These are intentionally left in different states.

## Website

The [GitBadges site](https://gitbadges.velox0.com) includes an interactive sample repository. Run `npm ci`, `npm test` and `npm start` from `website/` with Node.js 24. The Fastify preview listens on 127.0.0.1 port 4173.

The GitBadges website workflow checks pull requests and publishes `website/public/` to Cloudflare Pages on website changes to main. It can also be run manually on main. Set CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN in GitHub Actions secrets, granting Pages Edit for the hosting account. The workflow provisions the Direct Upload project and registers the custom hostname. DNS must point gitbadges.velox0.com at the project's pages.dev address. The published files contain no app builds, secrets or local repository data.
