#!/bin/sh
# Signs an app of ours with everything in it, for scripts/bundle.sh and scripts/release/make.sh.
# Usage: scripts/sign-app.sh NAME.app CERTIFICATE [TEAM] [--release]
# With the certificate of our team, macOS knows the app by the team, so it stays the same app when the certificate is
# renewed or is one of another kind. `--release` is for giving it to others: Apple wants the hardened runtime and its
# own time stamp then.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
app=$1 signer=$2 team=${3:-} kind=${4:-}
id=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
main=$(plutil -extract CFBundleExecutable raw "$app/Contents/Info.plist")
sign() {
    as=$1
    shift
    if [ -n "$team" ]; then
        rule="designated => anchor apple generic and identifier \"$as\" and certificate leaf[subject.OU] = \"$team\""
        set -- "-r=$rule" "$@"
    fi
    if [ "$kind" = --release ]; then
        set -- --timestamp --options runtime --entitlements "$here/release/entitlements.plist" "$@"
    else
        set -- --timestamp=none "$@"
    fi
    codesign --force --sign "$signer" --identifier "$as" "$@"
}
# What is inside comes first: the signature of the app covers it.
for path in "$app"/Contents/MacOS/*; do
    program=$(basename "$path")
    case "$program" in
    "$main") ;;
    shell.server) sign "$id.shells" "$path" ;;
    # The plugins of Miso Blocks, two of which have a server.
    git* | file_explorer* | miso_terminal) sign "$id.$(echo "$program" | tr _ -)" "$path" ;;
    *) sign "$id.${program##*.}" "$path" ;;
    esac
done
sign "$id" "$app"
codesign --verify --deep --strict "$app"
