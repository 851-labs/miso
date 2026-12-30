#!/bin/sh
# Says what the next snapshot of an app is, as NAME=VALUE lines. `is_needed=false` when nothing that goes into the app
# differs from its last snapshot or its last release. It needs the whole history, with the tags and `origin/snapshots`.
# Usage: scripts/release/snapshot-plan.sh code | text
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
app=${1:-}
. "$root/scripts/release/apps.sh"
cd "$root"
has_tag() { git rev-parse --quiet --verify "refs/tags/$1^{commit}" >/dev/null; }
# It leads to the version after the last release, which is this one unless that is out.
next=$version
if has_tag "$app-v$version"; then next=${version%.*}.$((${version##*.} + 1)); fi
last=$(git show origin/snapshots:Snapshots.json 2>/dev/null | jq -r --arg app "$app" '.[] | select(.app == $app) | .version')
for old in "$app-v$version" "$app-v$last"; do
    if ! has_tag "$old"; then continue; fi
    changed=$(sh scripts/release/changed.sh "$app" "$old")
    if [ -z "$changed" ]; then
        echo "Nothing in $name differs from $old" >&2
        echo "is_needed=false"
        exit 0
    fi
done
snapshot=$next-snapshot.$(git rev-list --count HEAD)
echo "is_needed=true"
echo "name=$name"
echo "version=$snapshot"
echo "tag=$app-v$snapshot"
echo "file=$(file_of "$snapshot")"
