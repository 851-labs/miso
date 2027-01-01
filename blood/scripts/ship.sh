#!/bin/sh
# Brings the commits of this worktree to main as one pull request, and merges it: ./b ship ["TITLE"] [--no-merge] [--reverts]
#
# The checks run here, before the push, on what main will be: it is merged into the worktree first. When it moves on
# meanwhile, that matters only when both changed the same lines. What doesn't show as a conflict, such as a call of a
# function that was renamed, shows in the check at the end, which is left out when main didn't move.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
MAX_MERGE_TRIES=6
MAX_FETCH_TRIES=5
title=""
merges=yes
for word in "$@"; do
    case "$word" in
    --no-merge) merges=no ;;
    --reverts) export CHECK_PUSH_REVERTS=no ;;
    -*) echo "ship: no option $word. Usage: ./b ship [\"TITLE\"] [--no-merge] [--reverts]" >&2; exit 2 ;;
    *) title=$word ;;
    esac
done
fail() { echo "ship: $*" >&2; exit 1; }
# A fetch fails when another worktree moves origin/main at the same moment, and the next one works.
fetch_main() {
    fetch_tries=1
    until fetch_error=$(git fetch -q origin main 2>&1); do
        if [ "$fetch_tries" = "$MAX_FETCH_TRIES" ]; then echo "ship: main isn't fetched: $fetch_error" >&2; return 1; fi
        fetch_tries=$((fetch_tries + 1))
        sleep 1
    done
}
if [ -n "$(git status --porcelain)" ]; then fail "commit first"; fi
fetch_main
count=$(git rev-list --no-merges --count origin/main..HEAD)
if [ "$count" = 0 ]; then fail "nothing here that main doesn't have"; fi
if [ -z "$title" ]; then
    if [ "$count" != 1 ]; then fail "$count commits become one on main: give it a title, ./b ship \"TITLE\""; fi
    title=$(git log -1 --no-merges --format=%s origin/main..HEAD)
fi
body=$(git log --reverse --no-merges --format=%B origin/main..HEAD)
# Whether git can't put HEAD and this commit together by itself.
has_conflict_with() { ! git merge-base --is-ancestor "$1" HEAD && ! git merge-tree --write-tree HEAD "$1" >/dev/null; }
# Another worktree can fetch at any moment, and all have the same origin/main.
main=$(git rev-parse origin/main)
if has_conflict_with "$main"; then
    fail "main changed the same lines. Run git merge origin/main, correct them and commit. Then ship again"
fi
# Commits that were shipped before are others on main, where they became one, so only the files tell.
if [ "$(git merge-tree --write-tree HEAD "$main")" = "$(git rev-parse "$main^{tree}")" ]; then
    fail "main has all of this already, so a pull request would be empty. To go on from main: git reset --keep origin/main"
fi
git merge -q --no-edit -m "Merge main" "$main"
# Main has its commits already when this is one that was shipped before.
tip=$(git rev-parse HEAD)
# The files that the hook checks. A merge below changes them.
checked_files=$(git rev-parse "HEAD^{tree}")
branch=ship/$(basename "$(git rev-parse --show-toplevel)")-$(git rev-parse --short HEAD)
git push -q origin "HEAD:refs/heads/$branch" || fail "not pushed"
url=$(gh pr create --base main --head "$branch" --title "$title" --body "$body")
echo "$url"
if [ "$merges" = no ]; then exit 0; fi
tries=0
until said=$(gh pr merge "$url" --squash --match-head-commit "$tip" 2>&1); do
    tries=$((tries + 1))
    if [ "$tries" = "$MAX_MERGE_TRIES" ]; then fail "$url isn't merged: $said"; fi
    fetch_main
    if has_conflict_with origin/main; then
        fail "main changed the same lines. Run git merge origin/main, correct them and commit. Then: git push origin HEAD:refs/heads/$branch && gh pr merge $url --squash"
    fi
    # GitHub knows nothing of merge=union in .gitattributes, so a page beside another new one in `pages.blood` is a conflict to it.
    case "$said" in *"not mergeable"* | *conflict*)
        if ! git merge-base --is-ancestor origin/main HEAD; then
            git merge -q --no-edit origin/main
            tip=$(git rev-parse HEAD)
            # Its tests have passed, and only lines of others came in.
            CHECK_PUSH_TESTS=no git push -q origin "HEAD:refs/heads/$branch" || fail "not pushed after the merge with main"
        fi
        ;;
    esac
    sleep 2
done
git push -q origin --delete "$branch" 2>/dev/null || true
fetch_main || fail "$url is merged, so don't ship it again. Only this worktree isn't on the new main"
if [ -n "$(git status --porcelain)" ] || [ "$(git rev-parse HEAD)" != "$tip" ]; then
    echo "merged. This worktree has changed meanwhile and stays as it is"
    exit 0
fi
git reset -q --keep origin/main
# When main has nothing else, it is what the check before the push has seen.
if [ "$(git rev-parse "HEAD^{tree}")" != "$checked_files" ] && ! said=$(./b check 2>&1); then
    echo "$said" >&2
    fail "merged, but main doesn't compile any more. Correct it now and ship again"
fi
echo "merged, and main compiles: $(git log -1 --format='%h %s')"
