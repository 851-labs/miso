#!/bin/sh
# What has to pass before a push, for what is new since main: the types, the style, and the tests in the
# folders of the changed files. Those of the code that calls them can be most of all, and are for ./b test on main.
# Live tests only run for the folders in live-before-push.txt. The hook .githooks/pre-push runs it.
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
if [ "${CHECK_PUSH_REVERTS:-yes}" = yes ]; then
    reverted=$(sh scripts/find-reverts.sh "$base" HEAD)
    if [ -n "$reverted" ]; then
        echo "$reverted" | head -20 >&2
        echo "check-push: $(echo "$reverted" | wc -l | tr -d ' ') files would go back to what main had before, and lose what others did since. Did a merge keep only one side? If you mean it: ./b ship --reverts" >&2
        exit 1
    fi
fi
if ! said=$(./b check 2>&1); then echo "$said" >&2; exit 1; fi
# The style takes longest, so the ordinary tests run beside it. Live ones can take minutes and wait for its answer.
style_output=$(mktemp)
trap 'rm -f "$style_output"' EXIT
./b style >"$style_output" 2>&1 &
style_process=$!
check_style() { if ! wait "$style_process"; then cat "$style_output" >&2; exit 1; fi; }
if [ "${CHECK_PUSH_TESTS:-yes}" = no ]; then check_style; echo "ok: types and style"; exit 0; fi
live=$(
    grep -v '^#' scripts/live-before-push.txt | while read -r folder; do
        if [ -n "$(git diff --name-only "$base" HEAD -- "$folder")" ]; then echo "$folder"; fi
    done
)
changed=$(git diff --name-only --relative "$base" HEAD -- 'apps/*.blood' 'pkg/*.blood' 'tools/*.blood')
if [ -z "$changed$live" ]; then check_style; echo "ok: types and style"; exit 0; fi
count=$(echo "$changed" | grep -c . || true)
if [ "$count" -gt "$MAX_TESTED_FILES" ]; then
    echo "$count files changed, so ordinary tests don't run here: run those of the packages that matter" >&2
    changed=
fi
# No path of ours has a space.
tests=$(
    for folder in $(for file in $changed; do dirname "$file"; done | sort -u); do
        for file in "$folder"/*.blood "$folder"/tests/*.blood; do
            if [ -f "$file" ] && grep -qE '^(@timeout[^"]*)?test "' "$file"; then echo "$file"; fi
        done
    done | sort -u
)
if [ -z "$tests$live" ]; then check_style; echo "ok: types and style. No tests ran"; exit 0; fi
passed() { echo "$said" | grep -o 'passed=[0-9]*' | tail -1 | cut -d= -f2; }
ordinary=0 real=0
if [ -n "$tests" ]; then
    if ! said=$(./b test $tests 2>&1); then echo "$said" >&2; check_style; exit 1; fi
    ordinary=$(passed)
fi
check_style
if [ -n "$live" ]; then
    if ! said=$(./b test $live --live 2>&1); then echo "$said" >&2; exit 1; fi
    real=$(passed)
fi
echo "ok: types, style, $ordinary tests and $real live ones"
