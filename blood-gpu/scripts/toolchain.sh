#!/bin/sh
# Prints the path of the compiler that workspace.blood names, and first installs it into blood-gpu/.toolchain,
# away from ~/.blood, if it isn't there. The checksum is that version's.
set -eu
sha256=d057a989731a975d68da322a5cee546b72dff5a0553ae9a7df0bf3cdbe2bf028
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' "$root/workspace.blood")
if [ -z "$version" ]; then echo "workspace.blood names no toolchain" >&2; exit 1; fi
dir="$root/.toolchain"
if [ -x "$dir/$version/blood" ]; then echo "$dir/$version/blood"; exit 0; fi
archive=blood-$version-macos-arm64.tar.gz
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ -n "${BLOOD_ARCHIVE:-}" ]; then
    cp "$BLOOD_ARCHIVE" "$work/$archive"
else
    curl -fsSL -o "$work/$archive" "https://github.com/anomalyco/blood/releases/download/v$version/$archive"
fi
echo "$sha256  $work/$archive" | shasum -a 256 -c - >/dev/null
mkdir -p "$work/out" "$dir/home"
tar -xzf "$work/$archive" -C "$work/out"
found=$(find "$work/out" -name blood -type f -perm -u+x | head -1)
mv "$(dirname "$found")" "$dir/$version"
echo "Blood $version is ready in $dir/$version" >&2
echo "$dir/$version/blood"
