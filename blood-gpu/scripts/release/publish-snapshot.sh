#!/bin/sh
# Publishes a snapshot as a release that is never the last one, and puts it into the list on the branch `snapshots`,
# where the apps look. That branch has only this file. A second run after a failure goes on where the first one stopped.
# Usage: scripts/release/publish-snapshot.sh FOLDER, with the zip in it. APP, NAME, VERSION, TAG and FILE are as
# scripts/release/snapshot-plan.sh says them. GH_TOKEN, GITHUB_REPOSITORY and GITHUB_SHA come from GitHub.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
zip=${1:?}/$FILE.zip
repo=$GITHUB_REPOSITORY
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

if gh release view "$TAG" -R "$repo" >/dev/null 2>&1; then
    # It can't be changed any more, so the list has to have the file that is out.
    gh release download "$TAG" -R "$repo" -p "$FILE.zip" -D "$work"
    zip=$work/$FILE.zip
else
    cat >"$work/notes.md" <<EOF
The newest work on $NAME, from $GITHUB_SHA. It can have bugs.

To get it, choose “Snapshot” as the Update Channel in the settings of $NAME, under Updates.
EOF
    gh release create "$TAG" -R "$repo" --target "$GITHUB_SHA" --title "$NAME $VERSION" --prerelease --latest=false \
        --notes-file "$work/notes.md" "$zip"
fi

if head=$(gh api "repos/$repo/git/ref/heads/snapshots" --jq .object.sha 2>/dev/null); then
    gh api "repos/$repo/contents/Snapshots.json?ref=$head" -H "Accept: application/vnd.github.raw+json" >"$work/old.json"
else
    # The first snapshot of all makes the branch. If there is one after all, making it fails, and nothing is lost.
    head=""
    echo "[]" >"$work/old.json"
fi
if jq -e --arg app "$APP" --arg version "$VERSION" 'any(.[]; .app == $app and .version == $version)' "$work/old.json" >/dev/null; then
    echo "$TAG is in the list already"
    exit 0
fi
sh "$here/list.sh" "$work/old.json" "$work/new.json" "$APP" "$VERSION" "$zip"
tree=$(jq -n --rawfile list "$work/new.json" \
    '{tree: [{path: "Snapshots.json", mode: "100644", type: "blob", content: $list}]}' |
    gh api "repos/$repo/git/trees" --input - --jq .sha)
commit=$(jq -n --arg tree "$tree" --arg head "$head" --arg message "$NAME $VERSION" \
    '{message: $message, tree: $tree, parents: (if $head == "" then [] else [$head] end)}' |
    gh api "repos/$repo/git/commits" --input - --jq .sha)
# Without force: whoever was faster stays, and this run fails.
if [ -n "$head" ]; then
    gh api -X PATCH "repos/$repo/git/refs/heads/snapshots" -f sha="$commit" -F force=false >/dev/null
else
    gh api "repos/$repo/git/refs" -f ref=refs/heads/snapshots -f sha="$commit" >/dev/null
fi
echo "Published $TAG"
