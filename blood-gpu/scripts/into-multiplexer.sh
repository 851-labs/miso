#!/bin/sh
# Brings an app from this checkout into the person's Miso Multiplexer: ./b preview shows it beside the installed one, ./b install
# replaces that one. `multiplexer preview` and `multiplexer install` do it.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
what=$1
app=${2:-}
usage() {
    echo "Usage: ./b preview APP [--says TEXT] [--name NAME] [--apps FOLDER] [-- WORDS]" >&2
    echo "       ./b install APP [--apps FOLDER]" >&2
    exit 2
}
case "$app" in "" | -*) usage ;; esac
shift 2
name= says= with= apps=
while [ $# -gt 0 ]; do
    case "$1" in
    --says) says=${2:?--says needs a text}; shift 2 ;;
    --name) name=${2:?--name needs a name}; shift 2 ;;
    --apps) apps=${2:?--apps needs a folder}; shift 2 ;;
    --) shift; for word in "$@"; do with="${with:+$with|}$word"; done; break ;;
    *) usage ;;
    esac
done
# The multiplexer can't be in one of its own panes. It opens beside the other one, with the same apps and other tabs.
if [ "$app" = multiplexer ] && [ "$what" = preview ]; then
    exec "$root/b" multiplexer --data "${TMPDIR:-/tmp}/multiplexer-preview"
fi
"$root/b" pack "$app" >&2
# b has a home of its own for the compiler. The apps are in the person's.
export HOME="${MISO_PERSON_HOME:-$HOME}"
if [ "$what" = install ]; then
    exec "$root/build/multiplexer" install "$root/build/$app.miso-app" ${apps:+--apps "$apps"}
fi
# Each branch has its own, so agents don't replace each other's.
if [ -z "$name" ]; then
    branch=$(git -C "$root" branch --show-current)
    name=$(printf '%s' "$app-${branch##*/}" | tr 'A-Z' 'a-z' | tr -cs 'a-z0-9' '-' | cut -c1-64)
    name=${name%-}
fi
if [ -z "$says" ]; then says=$(git -C "$root" log -1 --format=%s | cut -c1-250); fi
set -- preview "$root/apps/$app/miso.json" "$name" --says "$says"
if [ -n "$with" ]; then set -- "$@" --with "$with"; fi
if [ -n "$apps" ]; then set -- "$@" --apps "$apps"; fi
exec "$root/build/multiplexer" "$@"
