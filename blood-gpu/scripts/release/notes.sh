#!/bin/sh
# Prints what a release says about itself: the part of the app's changelog about this version, and how to get it.
# It stops when that isn't the newest one there.
# Usage: scripts/release/notes.sh APP VERSION FILE, as scripts/release/plan.sh gives them.
set -eu
[ $# -eq 3 ] || { echo "Usage: scripts/release/notes.sh APP VERSION FILE" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
log=apps/$1/CHANGELOG.md
case "$(grep -m 1 '^## ' "$root/$log")" in
"## $2 · "????-??-??) ;;
*) echo "$log doesn't begin with \"## $2 · DATE\"" >&2; exit 1 ;;
esac
said=$(awk '/^## / { n++; next } n == 1' "$root/$log")
[ -n "$said" ] || { echo "$log says nothing about $2" >&2; exit 1; }
printf '%s\n\n' "$said" | sed '/./,$!d'
echo "You need a Mac with Apple silicon and macOS 15 or later. Open \`$3.dmg\` and drag the app into Applications."
