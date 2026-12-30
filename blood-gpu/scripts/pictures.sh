#!/bin/sh
# Compares what Pixelbook and Miso Text draw with the approved pictures: ./b pictures [NAME ...] [--approve]
# A name is a section of Pixelbook or a window of Miso Text. Without one, all are
# drawn. --approve keeps the new ones.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
names=
approve=
for argument in "$@"; do
    case "$argument" in
    --approve) approve=--approve ;;
    -*) echo "pictures: no option is called $argument" >&2; exit 2 ;;
    *) names="$names $argument" ;;
    esac
done
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The names of each app that it knows. Several can know one.
mine() { for name in $names; do "build/$1" --list | cut -f 1 | grep -x -e "$name" || true; done; }
for app in pixelbook miso_text; do mine $app >"$work/$app"; done
for name in $names; do
    grep -q -x -e "$name" "$work/pixelbook" "$work/miso_text" || { echo "pictures: nothing is called \"$name\"" >&2; exit 2; }
done
# No run takes a minute. The alarm ends one that hangs.
draw() {
    if [ -n "$names" ] && [ ! -s "$work/$1" ]; then return 0; fi
    perl -e 'alarm 60; exec @ARGV' "build/$1" --pictures $approve $(cat "$work/$1")
}
draw pixelbook >"$work/pixelbook.out" 2>&1 & first=$!
draw miso_text >"$work/miso_text.out" 2>&1 & second=$!
failed=0
wait $first || failed=1
wait $second || failed=1
cat "$work/pixelbook.out" "$work/miso_text.out"
exit $failed
