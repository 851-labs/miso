#!/bin/sh
# Publishes a stable release with its files and the list of the newest versions, which the apps look for in the release
# that is marked as the latest. It can't be changed later, so it is published with all of them, or not at all.
# Usage: scripts/release/publish-stable.sh FOLDER, with the zip and the disk image in it. APP, NAME, VERSION, TAG and
# FILE are as scripts/release/plan.sh says them. GH_TOKEN, GITHUB_REPOSITORY and GITHUB_SHA come from GitHub.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
folder=${1:?}
repo=$GITHUB_REPOSITORY
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
sh "$here/notes.sh" "$APP" "$VERSION" "$FILE" >"$work/notes.md"
last=$(gh release view -R "$repo" --json tagName,assets \
    --jq 'select(any(.assets[]; .name == "Releases.json")) | .tagName')
[ -n "$last" ] || { echo "The last release has no Releases.json to carry on" >&2; exit 1; }
gh release download "$last" -R "$repo" -p Releases.json -D "$work"
sh "$here/list.sh" "$work/Releases.json" "$folder/Releases.json" "$APP" "$VERSION" "$folder/$FILE.zip"
gh release create "$TAG" -R "$repo" --target "$GITHUB_SHA" --title "$NAME $VERSION" --latest \
    --notes-file "$work/notes.md" "$folder/$FILE.zip" "$folder/$FILE.dmg" "$folder/Releases.json"
