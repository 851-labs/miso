#!/bin/sh
# Prints the path of the compiler that workspace.blood names, and first installs it into blood-gpu/.toolchain,
# away from ~/.blood, if it isn't there. The checksum is that version's.
set -eu
case "$(uname -s) $(uname -m)" in
"Linux aarch64") host=linux-arm64 sha256=5dfb7513c951b806aa32caf6c2bfedefd07e509571634624f5f27062ad219870 ;;
"Linux x86_64") host=linux-x86_64 sha256=48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6 ;;
*) host=macos-arm64 sha256=d057a989731a975d68da322a5cee546b72dff5a0553ae9a7df0bf3cdbe2bf028 ;;
esac
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' "$root/workspace.blood")
if [ -z "$version" ]; then echo "workspace.blood names no toolchain" >&2; exit 1; fi
dir="$root/.toolchain"
if [ -x "$dir/$version/blood" ]; then echo "$dir/$version/blood"; exit 0; fi
archive=blood-$version-$host.tar.gz
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ -n "${BLOOD_ARCHIVE:-}" ]; then
    cp "$BLOOD_ARCHIVE" "$work/$archive"
else
    curl -fsSL -o "$work/$archive" "https://github.com/anomalyco/blood/releases/download/v$version/$archive"
fi
echo "$sha256  $work/$archive" | $(command -v shasum >/dev/null && echo shasum -a 256 || echo sha256sum) -c - >/dev/null
mkdir -p "$work/out" "$dir/home"
tar -xzf "$work/$archive" -C "$work/out"
found=$(find "$work/out" -name blood -type f -perm -u+x | head -1)
mv "$(dirname "$found")" "$dir/$version"
echo "Blood $version is ready in $dir/$version" >&2
echo "$dir/$version/blood"
