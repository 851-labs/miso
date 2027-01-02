#!/bin/sh
# Runs a command of b in a checkout that all worktrees share, here or on another Mac: see tools/test_folders.
# Usage: scripts/test-folder.sh check|style|test|check-push [words]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
# A checkout without other worktrees has nobody to share with.
git_folder=$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || git_folder=
if [ -z "$(ls "$git_folder/worktrees" 2>/dev/null)" ]; then MISO_IN_PLACE=1 exec "$root/b" "$@"; fi
folder=${MISO_TESTS_FOLDER:-$HOME/Library/Caches/miso-tests}
# All worktrees have the same program as long as its code is the same, so only one of them builds it.
code=$(cd "$root" && ls tools/test_folders/*.blood tools/common/*.blood workspace.blood | grep -v _tests)
name=$(cd "$root" && cat $code | /usr/bin/openssl dgst -sha1 -r | cut -c1-16)
test -n "$name" || { echo "Cannot identify the test folder program" >&2; exit 1; }
program=$folder/bin/$name
if [ ! -x "$program" ]; then
    mkdir -p "$folder/bin"
    if ! sh "$root/scripts/tool.sh" test_folders built; then
        echo "test: the program for the test folders can't be built, so this runs in the worktree" >&2
        MISO_IN_PLACE=1 exec "$root/b" "$@"
    fi
    # Whole or not there, also when two bring it at once.
    cp "$root/build/tools/test_folders" "$program.$$"
    mv "$program.$$" "$program"
fi
MISO_ROOT=$root exec "$program" run "$@"
