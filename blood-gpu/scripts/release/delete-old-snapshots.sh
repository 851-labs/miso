#!/bin/sh
# Deletes all but the newest snapshots of an app, with their tags. It looks only at releases that are marked as no
# finished ones and have the tag of a snapshot of this app, so it can't take anything else.
# Usage: scripts/release/delete-old-snapshots.sh code | text. GH_TOKEN and GITHUB_REPOSITORY come from GitHub.
set -eu
KEPT_SNAPSHOTS=20
case "${1:-}" in code | text) app=$1 ;; *) echo "Usage: scripts/release/delete-old-snapshots.sh code | text" >&2; exit 2 ;; esac
all=$(gh api --paginate "repos/$GITHUB_REPOSITORY/releases?per_page=100" \
    --jq '.[] | select(.prerelease and (.draft | not)) | .tag_name')
# The last number grows with every commit.
old=$(echo "$all" | sed -En "s/^($app-v[0-9]+\.[0-9]+\.[0-9]+-snapshot\.)([0-9]+)\$/\2 \1\2/p" |
    sort -rn | tail -n "+$((KEPT_SNAPSHOTS + 1))" | cut -d ' ' -f 2)
for tag in $old; do
    gh release delete "$tag" -R "$GITHUB_REPOSITORY" --cleanup-tag --yes
    echo "Deleted $tag"
done
