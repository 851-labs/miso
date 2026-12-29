#!/bin/sh
# Says what the release of an app is, as NAME=VALUE lines, and stops when something doesn't fit.
# Usage: scripts/release/plan.sh code | text
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
app=${1:-}
case "$app" in
code) name="Miso Code" at=apps/code/shared/conversation/service.blood ;;
text) name="Miso Text" at=apps/text/client/state.blood ;;
*) echo "Usage: scripts/release/plan.sh code | text" >&2; exit 2 ;;
esac
version=$(plutil -extract version raw "$root/apps/$app/miso.json")
echo "$version" | grep -Eqx '(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}' || { echo "$version is no version" >&2; exit 1; }
# The app compares its own number with those of the releases.
inside=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$root/$at")
[ "$inside" = "$version" ] || { echo "$at says $inside, and apps/$app/miso.json $version" >&2; exit 1; }
notes=apps/$app/NOTES.md
[ "$(head -1 "$root/$notes")" = "# $name $version" ] || { echo "$notes isn't about $name $version" >&2; exit 1; }
echo "name=$name"
echo "version=$version"
echo "tag=$app-v$version"
# `updates.App.file` looks for this name.
echo "file=$(echo "$name" | tr ' ' '-')-$version"
