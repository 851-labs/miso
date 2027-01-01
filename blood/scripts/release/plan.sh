#!/bin/sh
# Says what the next release of an app is, as NAME=VALUE lines, and stops when something doesn't fit. A snapshot has
# `is_needed=false` when nothing that goes into the app differs from its last snapshot or its last stable release. It
# needs the whole history, with the tags and `origin/snapshots`.
# Usage: scripts/release/plan.sh code|text stable|snapshot [--dry-run]
# With --dry-run a stable one may be out already, and its changelog may still have entries in `unreleased`. A snapshot is needed
# then even when nothing changed.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
app=${1:-} channel=${2:-} dry=${3:-}
case "$channel:$dry" in
stable: | stable:--dry-run | snapshot: | snapshot:--dry-run) ;;
*) echo "Usage: scripts/release/plan.sh code|text stable|snapshot [--dry-run]" >&2; exit 2 ;;
esac
. "$root/scripts/release/apps.sh"
cd "$root"
has_tag() { git rev-parse --quiet --verify "refs/tags/$1^{commit}" >/dev/null; }
if [ "$channel" = stable ]; then
    if [ -z "$dry" ]; then
        if has_tag "$app-v$version"; then
            echo "$app-v$version is published already. A release needs a new version, see docs/RELEASES.md." >&2
            exit 1
        fi
        sh scripts/release/notes.sh "$app" "$version" "$(file_of "$version")" >/dev/null
    fi
else
    # It leads to the version after the last release, which is this one unless that is out.
    next=$version
    if has_tag "$app-v$version"; then next=${version%.*}.$((${version##*.} + 1)); fi
    last=$(git show origin/snapshots:Snapshots.json 2>/dev/null |
        jq -r --arg app "$app" '.[] | select(.app == $app) | .version')
    for old in "$app-v$version" "$app-v$last"; do
        if [ -n "$dry" ] || ! has_tag "$old"; then continue; fi
        changed=$(sh scripts/release/changed.sh "$app" "$old")
        if [ -z "$changed" ]; then
            echo "Nothing in $name differs from $old" >&2
            echo "is_needed=false"
            exit 0
        fi
    done
    version=$next-snapshot.$(git rev-list --count HEAD)
fi
echo "is_needed=true"
echo "name=$name"
echo "version=$version"
echo "tag=$app-v$version"
echo "file=$(file_of "$version")"
