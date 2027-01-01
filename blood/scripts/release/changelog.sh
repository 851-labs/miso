#!/bin/sh
# Makes the entries in apps/APP/changelog/unreleased into the page of the version in apps/APP/VERSION, with the date of
# today, and deletes them. Read the page after that: its lines are in the order of the names of the files.
# Usage: scripts/release/changelog.sh APP
set -eu
[ $# -eq 1 ] || { echo "Usage: scripts/release/changelog.sh APP" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
app=$1
. "$root/scripts/release/apps.sh"
log=$root/apps/$app/changelog
page=$log/$version.md
[ ! -e "$page" ] || { echo "apps/$app/changelog/$version.md is there already. Raise the number in apps/$app/VERSION first." >&2; exit 1; }
set -- "$log"/unreleased/*.md
[ -e "$1" ] || { echo "apps/$app/changelog/unreleased has no entries" >&2; exit 1; }
{
    printf '# %s · %s\n\n' "$version" "$(date +%Y-%m-%d)"
    # A file may end without a new line.
    for entry in "$@"; do printf '%s\n' "$(cat "$entry")"; done
} >"$page"
rm "$@"
echo "apps/$app/changelog/$version.md"
