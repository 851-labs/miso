#!/bin/sh
# Runs a tool of tools/, and builds it first when the code of the tools is newer than its program.
# Usage: scripts/tool.sh NAME [words]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
name=$1
shift
if [ ! -f "$root/tools/$name/main.blood" ]; then echo "There is no tool $name in tools/" >&2; exit 2; fi
made=$root/build/tools/$name
# Its own package and those of tools/ that it names. What those name themselves isn't looked at.
code=$(grep -o 'name: "tools\.[a-z_.]*"' "$root/tools/$name/package.blood" | cut -d'"' -f2 | tr . /)
if [ ! -x "$made" ] || [ -n "$(cd "$root" && find $code workspace.blood -newer "$made" | head -1)" ]; then
    mkdir -p "$root/build/tools"
    # The caller's folder and home stay as they are.
    (
        blood=$(sh "$root/scripts/toolchain.sh")
        . "$root/scripts/compiler-env.sh"
        cd "$root"
        "$blood" pkg fetch >/dev/null
        echo "Building the tool $name" >&2
        # Two at once each make their own, and the last one stays.
        said=$("$blood" build "tools.$name.main" -o "$made.$$" 2>&1) || { echo "$said" >&2; exit 1; }
        mv "$made.$$" "$made"
    )
fi
MISO_ROOT=$root exec "$made" "$@"
