#!/bin/sh
# Runs a tool of tools/, and builds it first when this Mac has no program of the same code yet.
# Usage: scripts/tool.sh NAME [words]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
name=$1
shift
if [ ! -f "$root/tools/$name/main.blood" ]; then echo "There is no tool $name in tools/" >&2; exit 2; fi
# The folders of its package and of all that it uses, also through others. Those from outside are in package.lock.
folders=$(cd "$root" && awk -v first="tools/$name" '
    function add(folder, file, line, word) {
        if (folder in seen) return
        seen[folder] = 1
        file = folder "/package.blood"
        while ((getline line < file) > 0) {
            is_ours[folder] = 1
            while (match(line, /name: "[^"]*"/)) {
                word = substr(line, RSTART + 7, RLENGTH - 8)
                line = substr(line, RSTART + RLENGTH)
                gsub(/\./, "/", word)
                if (word ~ /^(ui|abi)(\/|$)/) word = "upstream/" word
                add(word ~ /^tools\// ? word : "pkg/" word)
            }
        }
        close(file)
    }
    BEGIN { add(first); for (folder in is_ours) print folder }')
# What a program is made of. The times of the files say nothing where one worktree after the other brings its own, as in
# the test folders. A build loads no tests. Use the system digest program to avoid two Perl startups on every
# cache hit. Match the two spaces before each path in shasum's output so existing builds stay warm.
code=$(cd "$root" && {
    grep '^ *toolchain:' workspace.blood
    # No path of ours has a space.
    find package.lock $folders -type f ! -name '*_tests.blood' | sort -u | xargs /usr/bin/openssl dgst -sha1 -r | sed 's/ \*/  /'
} | /usr/bin/openssl dgst -sha1 -r | cut -c1-16)
test -n "$code" || { echo "Cannot identify the sources for $name" >&2; exit 1; }
made=$root/build/tools/$name
# A worktree from before this file wrote the code puts its program here without a word, and then that is the newer one.
if [ ! -x "$made" ] || [ "$made" -nt "$made.code" ] || [ "$(cat "$made.code" 2>/dev/null)" != "$code" ]; then
    mkdir -p "$root/build/tools"
    # The caller's folder and home stay as they are.
    (
        blood=$(sh "$root/scripts/toolchain.sh")
        . "$root/scripts/compiler-env.sh"
        # All checkouts with this cache share it, so only the first of them builds a tool.
        kept=$BLOOD_CACHE_DIR/tools/$name-$code
        if [ -x "$kept" ] && cp "$kept" "$made.$$"; then
            touch "$kept"
        else
            cd "$root"
            "$blood" pkg fetch >/dev/null
            echo "Building the tool $name" >&2
            # Two at once each make their own, and the last one stays.
            said=$("$blood" build "tools.$name.main" -o "$made.$$" 2>&1) || { echo "$said" >&2; exit 1; }
            mkdir -p "$BLOOD_CACHE_DIR/tools"
            find "$BLOOD_CACHE_DIR/tools" -type f -mtime +7 -delete
            cp "$made.$$" "$kept.$$"
            mv "$kept.$$" "$kept"
        fi
        # Without the word for the old one until the new one is there.
        rm -f "$made.code"
        mv "$made.$$" "$made"
        echo "$code" >"$made.code.$$"
        mv "$made.code.$$" "$made.code"
    )
fi
MISO_ROOT=$root exec "$made" "$@"
