#!/bin/sh
# Prints the files that go into an app and differ from COMMIT, for scripts/release/plan.sh. It follows the
# packages from the programs of the app on, and needs no compiler. The license notices go into every app.
# Usage: scripts/release/changed.sh code | text COMMIT
set -eu
[ $# -eq 2 ] || { echo "Usage: scripts/release/changed.sh code | text COMMIT" >&2; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
app=$1
cd "$root"
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
git diff --name-only --no-renames --relative "$2" HEAD -- . >"$work/all"
git ls-files -- '*/package.blood' >"$work/packages"
# In `test_deps` are those that only tests have.
xargs awk '
    FNR == 1 { folder = FILENAME; sub(/\/package\.blood$/, "", folder); from = ""; list = 0 }
    { sub(/^[ \t]*\/\/.*/, "") }
    from == "" && /(^|[^_a-z])name: "/ { split($0, part, "\""); from = part[2]; print "at", from, folder }
    /(^|[^_a-z])deps: *\[/ { list = 1 }
    /test_deps: *\[/ { list = 0 }
    list { rest = $0
        while (match(rest, /(^|[^_a-z])name: "[^"]*"/)) {
            split(substr(rest, RSTART, RLENGTH), part, "\""); print "dep", from, part[2]
            rest = substr(rest, RSTART + RLENGTH)
        } }
    list && /^    \]/ { list = 0 }
' <"$work/packages" >"$work/graph"
programs=$(sh "$root/scripts/bundle.sh" "$app" --programs)
awk -v programs="$programs" '
    FILENAME == ARGV[1] && $1 == "at" { folder[$2] = $3; is_package[$3] = 1; next }
    FILENAME == ARGV[1] { deps[$2] = deps[$2] " " $3; next }
    !started { started = 1
        count = split(programs, todo, " ")
        for (i = 1; i <= count; i++) {
            if (seen[todo[i]]++) continue
            if (!(todo[i] in folder)) { print "No package is called " todo[i] >"/dev/stderr"; exit 1 }
            used[folder[todo[i]]] = 1
            n = split(deps[todo[i]], more, " ")
            for (j = 1; j <= n; j++) if (more[j] in folder) todo[++count] = more[j]
        }
    }
    # bundle.sh copies the notices into Resources and the renderer embeds them in every program.
    $0 == "THIRD_PARTY_NOTICES.md" { print; next }
    /_tests\.blood$/ || /\.md$/ || /\/(tests|pictures|speed)\// { next }
    # What an app is built with, for all of them.
    /^(b|workspace\.blood|package\.lock)$/ || /^scripts\/(app-icon\.swift|bundle\.sh|compiler-env\.sh|sign-app\.sh|toolchain\.sh)$/ { print; next }
    /^scripts\/release\/(entitlements\.plist|make\.sh)$/ { print; next }
    # The package of a file is in the nearest folder that has one.
    { at = $0
      while (sub(/\/[^\/]*$/, "", at)) if (at in is_package) { if (at in used) print; break } }
' "$work/graph" "$work/all"
