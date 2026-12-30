#!/bin/sh
# Gives an app another version for one build, on the runner that makes a snapshot. Nobody commits that.
# Usage: scripts/release/set-version.sh code | text VERSION
set -eu
[ $# -eq 2 ] || { echo "Usage: scripts/release/set-version.sh code | text VERSION" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
app=$1
. "$root/scripts/release/apps.sh"
echo "$2" | grep -Eqx '[0-9]+(\.[0-9]+){2}-snapshot\.[0-9]+' || { echo "$2 is no snapshot" >&2; exit 1; }
echo "$2" >"$root/apps/$app/VERSION"
new=$(sed "s/^\(pub const [A-Z_]*VERSION: str = \)\"$version\"\$/\1\"$2\"/" "$root/$source")
printf '%s\n' "$new" >"$root/$source"
grep -q "VERSION: str = \"$2\"\$" "$root/$source" || { echo "$source has no version to change" >&2; exit 1; }
