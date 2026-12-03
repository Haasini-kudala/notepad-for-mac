#!/bin/bash
set -euo pipefail

fail() { printf '%s\n' "$1" >&2; exit 1; }

[[ "$(uname -s)" == Darwin ]] || fail 'Build the disk image on macOS 13 or later.'
release=false
case "$#:${1:-}" in
    0:) ;;
    1:--release) release=true ;;
    *) fail 'Usage: scripts/package-dmg.sh [--release]' ;;
esac

project_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$project_directory/Resources/Info.plist")"
[[ "$version" =~ ^[0-9]+(\.[0-9]+)*$ ]] || fail 'Expected a numeric app version in Info.plist.'
build_directory="$project_directory/build"
filename="Notepad-${version}-preview.dmg"
sign_identity=-
if [[ "$release" == true ]]; then
    [[ -n "${NOTEPAD_SIGN_IDENTITY:-}" ]] || fail 'Set NOTEPAD_SIGN_IDENTITY to your Developer ID Application identity.'
    [[ -n "${NOTEPAD_NOTARY_PROFILE:-}" ]] || fail 'Set NOTEPAD_NOTARY_PROFILE to your notarytool Keychain profile name.'
    filename="Notepad-${version}.dmg"
    sign_identity="$NOTEPAD_SIGN_IDENTITY"
fi

mkdir -p "$build_directory"
output="$build_directory/$filename"
[[ ! -d "$output" && ! -L "$output" ]] || fail "Move the existing directory or link at $output before packaging."
background="$project_directory/Resources/InstallerBackground.png"
# Keep staging in the system temporary directory to avoid Finder metadata from synced workspaces.
work="$(mktemp -d "${TMPDIR:-/tmp}/notepad-dmg.XXXXXXXX")"
app="$work/Notepad.app"
image="$work/$filename"
mountpoint="$work/mounted"
mounted=false
cleanup() {
    if [[ "$mounted" == true ]] && ! hdiutil detach "$mountpoint" >/dev/null; then
        printf 'Could not eject the disk image at %s. Temporary files are in %s.\n' "$mountpoint" "$work" >&2
        return
    fi
    rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir "$mountpoint"
NOTEPAD_SIGN_IDENTITY="$sign_identity" "$project_directory/scripts/build.sh" --universal "$app"

if [[ "$release" == true ]]; then
    # Apple's Developer ID Application certificate extension.
    codesign --verify --strict --all-architectures \
        -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
fi
python3 -m pip --isolated --disable-pip-version-check install --quiet \
    --require-hashes --only-binary=:all: --no-cache-dir --target "$work/layout-tools" \
    -r "$project_directory/scripts/installer-requirements.txt"
# Backport the Finder background fix from dmgbuild 1.6.7 for the system Python 3.9.
# Keep the background alias and omit the bookmark that causes Finder to discard the view options.
python3 - "$work/layout-tools/dmgbuild/core.py" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1])
code = source.read_text(encoding="utf-8")
bookmark = "            background_bmk = Bookmark.for_file(path_in_image)\n"
if code.count(bookmark) != 1:
    raise SystemExit("Recheck the dmgbuild Finder bookmark workaround for this version.")
source.write_text(code.replace(bookmark, ""), encoding="utf-8")
PY
PYTHONPATH="$work/layout-tools" PYTHONNOUSERSITE=1 python3 -m dmgbuild \
    -s "$project_directory/scripts/installer-layout.py" \
    -D "app=$app" -D "background=$background" "Notepad Installer" "$image"
if [[ "$release" == true ]]; then
    codesign --timestamp --sign "$NOTEPAD_SIGN_IDENTITY" "$image"
    xcrun notarytool submit "$image" --keychain-profile "$NOTEPAD_NOTARY_PROFILE" \
        --wait --output-format plist > "$work/submission.plist"
    status="$(/usr/libexec/PlistBuddy -c 'Print :status' "$work/submission.plist")"
    if [[ "$status" != Accepted ]]; then
        submission="$(/usr/libexec/PlistBuddy -c 'Print :id' "$work/submission.plist")"
        fail "Apple notarization returned $status for submission $submission. Review its notarytool log."
    fi
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
    spctl --assess --type open --context context:primary-signature "$image"
fi

hdiutil verify "$image"
hdiutil attach -nobrowse -readonly -mountpoint "$mountpoint" "$image"
mounted=true
[[ "$(readlink "$mountpoint/Applications")" == /Applications ]] || fail 'The disk image is missing its Applications shortcut.'
[[ -s "$mountpoint/.DS_Store" ]] && cmp -s "$background" "$mountpoint/.background.png" ||
    fail 'The disk image is missing its Finder window layout or background.'
PYTHONPATH="$work/layout-tools" PYTHONNOUSERSITE=1 python3 - "$mountpoint/.DS_Store" <<'PY'
import sys
from ds_store import DSStore

with DSStore.open(sys.argv[1], "r") as store:
    view = store["."]["icvp"]
    if view["textSize"] > 16:
        raise SystemExit("Finder ignores the installer layout when icon labels exceed 16 points.")
    if view["backgroundType"] != 2 or not view.get("backgroundImageAlias"):
        raise SystemExit("The installer icon view is missing its background picture.")
PY
codesign --verify --deep --strict --all-architectures "$mountpoint/Notepad.app"
architectures="$(xcrun lipo -archs "$mountpoint/Notepad.app/Contents/MacOS/Notepad")"
[[ " $architectures " == *" arm64 "* && " $architectures " == *" x86_64 "* ]] ||
    fail "The app must contain arm64 and x86_64 builds. Found: $architectures"
hdiutil detach "$mountpoint"
mounted=false
mv -f "$image" "$output"
printf 'Created %s\n' "$output"
