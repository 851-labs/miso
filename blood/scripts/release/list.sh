#!/bin/sh
# Writes the list with the newest version of each app that the apps read, see pkg/updates/releases.blood: every release
# has the one of the finished versions, and the branch `snapshots` that of the snapshots. It uses jq, as nothing that
# has to be built runs where releases are published.
# Usage: scripts/release/list.sh OLD NEW APP VERSION ZIP. OLD is the list before.
set -eu
[ $# -eq 5 ] || { echo "Usage: scripts/release/list.sh OLD NEW APP VERSION ZIP" >&2; exit 2; }
sum=$(if command -v sha256sum >/dev/null; then sha256sum "$5"; else shasum -a 256 "$5"; fi | cut -d ' ' -f 1)
size=$(wc -c <"$5" | tr -d ' ')
# An older version would never be taken, and nobody would notice.
jq --arg app "$3" --arg version "$4" --argjson size "$size" --arg sha256 "$sum" '
    def parts: if test("^(0|[1-9][0-9]*)(\\.(0|[1-9][0-9]*)){2}(-snapshot\\.(0|[1-9][0-9]*))?$")
        then split("-snapshot.") | (.[0] / "." | map(tonumber)) + (.[1:] | map(tonumber))
        else error("\(.) is no version") end;
    if any(.[]; .app == $app and (.version | parts) >= ($version | parts))
    then error("\($app) \($version) isn’t after the one that is out") else . end
    | map(select(.app != $app)) + [{app: $app, version: $version, size: $size, sha256: $sha256}]
    | sort_by(.app)' "$1" >"$2"
