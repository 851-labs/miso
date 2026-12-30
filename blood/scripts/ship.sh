#!/bin/sh
# Brings the commits of this worktree to main as one pull request, and merges it: ./b ship ["TITLE"] [--no-merge] [--reverts]
#
# The checks run here, before the push. Main may have moved on meanwhile: that matters only when both changed the same
# lines. What doesn't show as a conflict, such as a call of a function that was renamed, shows in the check at the end.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
MAX_MERGE_TRIES=6
title=""
merges=yes
can_revert=no
for word in "$@"; do
    case "$word" in
    --no-merge) merges=no ;;
    --reverts) can_revert=yes ;;
    -*) echo "ship: no option $word. Usage: ./b ship [\"TITLE\"] [--no-merge] [--reverts]" >&2; exit 2 ;;
    *) title=$word ;;
    esac
done
fail() { echo "ship: $*" >&2; exit 1; }
if [ -n "$(git status --porcelain)" ]; then fail "commit first"; fi
git fetch -q origin main
count=$(git rev-list --count origin/main..HEAD)
if [ "$count" = 0 ]; then fail "nothing here that main doesn't have"; fi
if [ -z "$title" ]; then
    if [ "$count" != 1 ]; then fail "$count commits become one on main: give it a title, ./b ship \"TITLE\""; fi
    title=$(git log -1 --format=%s)
fi
reverted=$(sh scripts/find-reverts.sh "$(git merge-base origin/main HEAD)" HEAD)
if [ -n "$reverted" ] && [ "$can_revert" = no ]; then
    echo "$reverted" | head -20 >&2
    fail "$(echo "$reverted" | wc -l | tr -d ' ') files would go back to what main had before, and lose what others did since. Did a merge keep only one side? If you mean it: ./b ship --reverts"
fi
# Main has its commits already when this is one that was shipped before.
tip=$(git rev-parse HEAD)
branch=ship/$(basename "$(git rev-parse --show-toplevel)")-$(git rev-parse --short HEAD)
git push -q origin "HEAD:refs/heads/$branch" || fail "not pushed"
body=$(git log --reverse --format=%B origin/main..HEAD)
url=$(gh pr create --base main --head "$branch" --title "$title" --body "$body")
echo "$url"
if [ "$merges" = no ]; then exit 0; fi
tries=0
until said=$(gh pr merge "$url" --squash --match-head-commit "$tip" 2>&1); do
    tries=$((tries + 1))
    if [ "$tries" = "$MAX_MERGE_TRIES" ]; then fail "$url isn't merged: $said"; fi
    git fetch -q origin main
    if ! git merge-base --is-ancestor origin/main HEAD && ! git merge-tree --write-tree HEAD origin/main >/dev/null; then
        fail "main changed the same lines. Run git merge origin/main, correct them and commit. Then: git push origin HEAD:refs/heads/$branch && gh pr merge $url --squash"
    fi
    # GitHub knows nothing of merge=union in .gitattributes, so a line in the same changelog is a conflict to it.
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
git fetch -q origin main
if [ -n "$(git status --porcelain)" ] || [ "$(git rev-parse HEAD)" != "$tip" ]; then
    echo "merged. This worktree has changed meanwhile and stays as it is"
    exit 0
fi
git reset -q --keep origin/main
if ! said=$(./b check 2>&1); then
    echo "$said" >&2
    fail "merged, but main doesn't compile any more. Correct it now and ship again"
fi
echo "merged, and main compiles: $(git log -1 --format='%h %s')"
