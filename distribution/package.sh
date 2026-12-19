#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
output=${1:?Pass an output directory for the DMG and checksum}
mkdir -p "$output"
output=$(cd "$output" && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
stage="$tmp/image"
app="$stage/GitBadges.app"
plugin="$app/Contents/PlugIns/GitBadgesSync.appex"

xcodebuild -quiet -project GitBadges.xcodeproj -scheme GitBadges \
    -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$tmp/build" ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
    CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM='' \
    SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) GITBADGES_PREVIEW' build

mkdir "$stage"
ditto "$tmp/build/Build/Products/Release/GitBadges.app" "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
if [[ "${GITHUB_REF_TYPE:-}" == tag && "${GITHUB_REF_NAME:-}" != "v$version" ]]; then
    echo "Release tag ${GITHUB_REF_NAME:-} does not match app version v$version" >&2
    exit 1
fi
for bundle in "$app" "$plugin"; do
    test "$(plutil -extract CFBundleShortVersionString raw "$bundle/Contents/Info.plist")" = "$version"
    plutil -remove BadgeGroup "$bundle/Contents/Info.plist"
    binary="$bundle/Contents/MacOS/$(plutil -extract CFBundleExecutable raw "$bundle/Contents/Info.plist")"
    for arch in arm64 x86_64; do
        lipo -archs "$binary" | grep -qw "$arch"
    done
done

# Sign inside out. No private keys or development team entitlements in CI.
codesign --force --sign - --entitlements distribution/Finder.entitlements "$plugin"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"

# Write Finder's layout directly so CI needs no running Finder or UI scripting.
/usr/bin/python3 -m venv "$tmp/env"
"$tmp/env/bin/python" -m pip install --quiet --disable-pip-version-check \
    --only-binary=:all: --require-hashes -r distribution/requirements.txt
xcrun swift distribution/Background.swift "$tmp"
"$tmp/env/bin/dmgbuild" -s distribution/layout.py -D app="$app" \
    -D background="$tmp/background.png" GitBadges "$output/GitBadges.dmg"
cd "$output"
hdiutil verify GitBadges.dmg
(
    mount="$tmp/mount"
    mkdir "$mount"
    hdiutil attach -readonly -nobrowse -mountpoint "$mount" GitBadges.dmg
    trap 'hdiutil detach "$mount"' EXIT
    test "$(readlink "$mount/Applications")" = /Applications
    test -s "$mount/.DS_Store"
    test -s "$mount/.background.tiff"
    test "$(GetFileInfo -aC "$mount")" = 1
    cmp "$mount/.VolumeIcon.icns" "$app/Contents/Resources/AppIcon.icns"
    codesign --verify --strict --deep "$mount/GitBadges.app"
)
test "$(stat -f %z GitBadges.dmg)" -le 26214400
shasum -a 256 GitBadges.dmg > GitBadges.dmg.sha256
