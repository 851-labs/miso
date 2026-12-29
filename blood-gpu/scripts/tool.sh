#!/bin/sh
# Runs a tool of tools/, and builds it first when the code of the tools is newer than its program.
# Usage: scripts/tool.sh NAME [words]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
name=$1
shift
if [ ! -f "$root/tools/$name/main.blood" ]; then echo "There is no tool $name in tools/" >&2; exit 2; fi
made=$root/build/tools/$name
if [ ! -x "$made" ] || [ -n "$(find "$root/tools/common" "$root/tools/$name" "$root/workspace.blood" -newer "$made" | head -1)" ]; then
    mkdir -p "$root/build/tools"
    # The caller's folder and home stay as they are.
    (
        blood=$(sh "$root/scripts/toolchain.sh")
        . "$root/scripts/compiler-env.sh"
        cd "$root"
        "$blood" pkg fetch >/dev/null
        "$blood" build "tools.$name.main" -o "$made.new" >&2
        mv "$made.new" "$made"
    )
fi
MISO_ROOT=$root exec "$made" "$@"
