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

**Build macOS DMG** runs only when you push a version tag such as `v1.2.3` or start it manually from GitHub Actions. Ordinary branch pushes skip packaging.

- A tag matching `vMAJOR.MINOR.PATCH` publishes a private release under that tag.
- A manual run on `main` publishes a private `preview-<run number>` release.
- A manual run on another ref produces an Actions artifact only.

The workflow runs the tests, builds both architectures, checks the ad hoc signatures and verifies the disk image. The `GitBadges-macOS` artifact contains the DMG and SHA-256 checksum. Each published release updates the download on the website.

To build the installer on a Mac with Xcode, run `distribution/package.sh /tmp/GitBadges-dist`. The script installs hash-pinned packaging dependencies in a temporary Python environment. It renders the artwork in `distribution/Background.swift` at 1× and 2×, then uses `distribution/layout.py` to position the icons and set the mounted volume icon. Keep the arrow and icon centers aligned when editing the layout. Packaging mounts the finished image read-only to verify the artwork, volume icon, Applications link and app signature.

For local site previews and Cloudflare deployment, see the [website guide](../website/README.md).
