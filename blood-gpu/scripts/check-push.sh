#!/bin/sh
# What has to pass before a push, for what is new since main: the types, the style, and the tests in the
# folders of the changed files. Those of the code that calls them can be most of all, and are for ./b test on main. The hook .githooks/pre-push runs it.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
# Above this many files a change is about the whole repository, and its tests are most of them.
MAX_TESTED_FILES=40
if [ -n "$(git status --porcelain)" ]; then
    echo "check-push: commit first. The checks look at the files, not at the commit." >&2
    exit 1
fi
base=$(git merge-base HEAD origin/main)
if [ -z "$(git diff --name-only "$base" HEAD -- .)" ]; then exit 0; fi
if ! said=$(./b check 2>&1); then echo "$said" >&2; exit 1; fi
if ! said=$(./b style 2>&1); then echo "$said" >&2; exit 1; fi
if [ "${CHECK_PUSH_TESTS:-yes}" = no ]; then echo "ok: types and style"; exit 0; fi
changed=$(git diff --name-only --relative "$base" HEAD -- 'apps/*.blood' 'pkg/*.blood' 'tools/*.blood')
if [ -z "$changed" ]; then echo "ok: types and style"; exit 0; fi
count=$(echo "$changed" | wc -l | tr -d ' ')
if [ "$count" -gt "$MAX_TESTED_FILES" ]; then
    echo "ok: types and style. $count files changed: no tests ran, so run those of the packages that matter"
    exit 0
fi
# No path of ours has a space.
tests=$(
    for folder in $(echo "$changed" | xargs -n 1 dirname | sort -u); do
        for file in "$folder"/*.blood "$folder"/tests/*.blood; do
            if [ -f "$file" ] && grep -q '^test "' "$file"; then echo "$file"; fi
        done
    done | sort -u
)
if [ -z "$tests" ]; then echo "ok: types and style. There are no tests beside these files"; exit 0; fi
# For a file that isn't only tests Blood adds those of whatever calls it. The names of the namespaces keep them out.
names=$(sed -n 's/^namespace \([a-z0-9_.]*\).*/-k \1./p' $tests | sort -u)
if ! said=$(./b test $tests $names 2>&1); then echo "$said" >&2; exit 1; fi
echo "ok: types, style and $(echo "$said" | grep -o 'passed=[0-9]*' | tail -1 | cut -d= -f2) tests"
