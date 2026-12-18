# GitBadges development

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

For local site previews and Cloudflare deployment, see the [website guide](../website/README.md).
