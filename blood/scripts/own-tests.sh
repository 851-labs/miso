#!/bin/sh
# ./b test with a path runs the tests that are in it. For code with tests in the same file Blood adds those of all
# that calls it, which --callers keeps. This prints what leaves them out: `-k` with each namespace of the paths.
set -eu
# VS Code passes absolute paths, including spaces and glob characters in the workspace name.
# Keep the file list in find's line format through the namespace scan.
IFS='
'
set -f
paths= before=
for argument in "$@"; do
    case "$before" in --tag | --skip-tag | --engine | --timeout | --seed | --seeds | --fuzz | --trials | --shrink-probes | --slowest | --slot | --db) before=; continue ;; esac
    before=$argument
    case "$argument" in
    # Whoever says which tests, or takes the last ones again, gets those.
    -k | --exact | --all-reaching | --last | --failed | --trace | --replay | --replay=*) exit 0 ;;
    -*) continue ;;
    esac
    # The name of a function or of a test.
    if [ ! -e "$argument" ]; then exit 0; fi
    paths="${paths:+$paths$IFS}$argument"
done
if [ -z "$paths" ]; then exit 0; fi
files=$(find $paths -name '*.blood' ! -name package.blood)
if [ -z "$files" ]; then exit 0; fi
# A test without a namespace has no name to go by, so then all run.
if [ -n "$(grep -L '^namespace ' $files)" ]; then exit 0; fi
# A single declaration before the first item needs no lexer. Later ones may be source examples in strings.
if ! declarations=$(awk '
    FNR == 1 { body = 0 }
    /^[[:space:]]*($|\/\/)/ { next }
    /^namespace / { if (body) exit 1; print }
    { body = 1 }
' $files); then
    declarations=$(sh scripts/tool.sh test_runner --namespaces $files)
fi
# One that lies in another is in it already.
printf '%s\n' "$declarations" | sed -n 's/^namespace \([^ ;{]*\).*/\1./p' | sort -u |
    awk 'last == "" || index($0, last) != 1 { print "-k"; print; last = $0 }'
