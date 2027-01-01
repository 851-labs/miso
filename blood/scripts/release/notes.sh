#!/bin/sh
# Prints what a release says about itself: the page of this version in the app's changelog, and how to get it.
# It stops when there is none, or when an entry still waits in `unreleased`.
# Usage: scripts/release/notes.sh APP VERSION FILE, as scripts/release/plan.sh gives them.
set -eu
[ $# -eq 3 ] || { echo "Usage: scripts/release/notes.sh APP VERSION FILE" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
log=apps/$1/changelog/$2.md
[ -f "$root/$log" ] || { echo "There is no $log. scripts/release/changelog.sh $1 makes it." >&2; exit 1; }
for entry in "$root/apps/$1/changelog/unreleased"/*.md; do
    [ ! -e "$entry" ] || { echo "$log leaves out unreleased/$(basename "$entry")" >&2; exit 1; }
done
case "$(head -n 1 "$root/$log")" in
"# $2 · "????-??-??) ;;
*) echo "$log doesn't begin with \"# $2 · DATE\"" >&2; exit 1 ;;
esac
said=$(sed 1d "$root/$log")
[ -n "$said" ] || { echo "$log says nothing about $2" >&2; exit 1; }
printf '%s\n\n' "$said" | sed '/./,$!d'
echo "You need a Mac with Apple silicon and macOS 15 or later. Open \`$3.dmg\` and drag the app into Applications."
