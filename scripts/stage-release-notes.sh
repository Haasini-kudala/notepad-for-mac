#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || -z "$1" || "$2" != *.dmg || ! -f "$2" ]]; then
    printf '%s\n' 'Usage: scripts/stage-release-notes.sh <GitHub release tag> <staged .dmg path>' >&2
    exit 1
fi

notes="${2%.dmg}.md"
if [[ -e "$notes" || -L "$notes" ]]; then
    printf 'Release notes already exist at %s. Use a fresh staging directory.\n' "$notes" >&2
    exit 1
fi

body="$(gh release view --repo kudala-bharani/notepad-for-mac --json body --jq '.body // ""' -- "$1")"
if [[ "$body" =~ [^[:space:]] ]]; then
    # Preserve GitHub's Markdown in the sidecar Sparkle matches by archive basename.
    (set -o noclobber; printf '%s\n' "$body" > "$notes")
    printf 'Staged release notes at %s.\n' "$notes"
else
    printf 'GitHub release %s has no notes.\n' "$1"
fi
