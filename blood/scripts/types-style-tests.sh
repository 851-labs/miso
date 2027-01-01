#!/bin/sh
# ./b check-push [TEST FILE ...]: the types, the style and the tests in these files, for scripts/check-push.sh.
# They are one command so that they get one test folder: there the style and the tests find what the check has compiled.
# In another one they would wait for it, and then compile all of it again.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
# A second for most of what the style can have against the code. The compiler takes much longer.
"$root/b" style --text
"$root/b" check
if [ $# = 0 ]; then exec "$root/b" style; fi
style_output=$(mktemp)
"$root/b" style >"$style_output" 2>&1 &
style_process=$!
trap 'kill "$style_process" 2>/dev/null || true; rm -f "$style_output"' EXIT
trap 'exit 130' INT TERM
result=0
"$root/b" test "$@" || result=$?
wait "$style_process" || result=1
cat "$style_output"
exit "$result"
