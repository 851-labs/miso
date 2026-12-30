#!/bin/sh
# Says what the release of an app is, as NAME=VALUE lines, and stops when something doesn't fit.
# Usage: scripts/release/plan.sh code | text
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
app=${1:-}
. "$root/scripts/release/apps.sh"
echo "name=$name"
echo "version=$version"
echo "tag=$app-v$version"
file=$(file_of "$version")
sh "$root/scripts/release/notes.sh" "$app" "$version" "$file" >/dev/null
echo "file=$file"
