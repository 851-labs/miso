#!/bin/sh
# Signs an app with the Developer ID, has Apple look at it, and makes the two files of a release: the zip, which the
# app brings itself up to date with, and the disk image for people. The app is never started here.
# Usage: scripts/release/make.sh NAME.app FILE OUT [--zip-only], without the disk image for a snapshot
# FILE is the name without its ending. TEAM, KEYCHAIN_FOLDER, APPLE_API_KEY_ID and APPLE_API_ISSUER_ID come from the
# environment.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
app=${1:?} file=${2:?} out=${3:?}
name=$(basename "$app" .app)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$out"
keychain=$KEYCHAIN_FOLDER/signing.keychain-db
signer=$(security find-identity -v -p codesigning "$keychain" |
    sed -n "s/^ *[0-9]*) \([0-9A-F]\{40\}\) \"Developer ID Application: .*($TEAM)\".*/\1/p" | head -1)
[ -n "$signer" ] || { echo "The keychain has no valid Developer ID of the team $TEAM" >&2; exit 1; }

# Apple's answer can take a while. It says what it didn't like in a log of its own.
notarize() {
    what=$1
    set -- --key "$KEYCHAIN_FOLDER/notary.p8" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID"
    xcrun notarytool submit "$what" "$@" --wait --timeout 40m --output-format json >"$work/answer.json" || true
    if [ "$(plutil -extract status raw "$work/answer.json" 2>/dev/null)" = Accepted ]; then return; fi
    cat "$work/answer.json" >&2
    if id=$(plutil -extract id raw "$work/answer.json" 2>/dev/null); then xcrun notarytool log "$id" "$@" >&2; fi
    echo "Apple didn't accept $(basename "$what")" >&2
    exit 1
}

sh "$here/../sign-app.sh" "$app" "$signer" "$TEAM" --release
ditto -c -k --keepParent "$app" "$work/app.zip"
notarize "$work/app.zip"
xcrun stapler staple -q "$app"
spctl --assess --type execute --verbose "$app"
ditto -c -k --keepParent "$app" "$out/$file.zip"
if [ "${4:-}" = --zip-only ]; then exit 0; fi

mkdir "$work/disk"
ditto "$app" "$work/disk/$name.app"
ln -s /Applications "$work/disk/Applications"
# A runner is sometimes still busy with the last image.
tries=0
until hdiutil create -quiet -ov -fs HFS+ -format UDZO -volname "$name" -srcfolder "$work/disk" "$out/$file.dmg"; do
    tries=$((tries + 1))
    [ "$tries" -lt 5 ] || exit 1
    sleep 5
done
id=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
codesign --timestamp --sign "$signer" --identifier "$id.dmg" "$out/$file.dmg"
notarize "$out/$file.dmg"
xcrun stapler staple -q "$out/$file.dmg"
spctl --assess --type open --context context:primary-signature --verbose "$out/$file.dmg"
(cd "$out" && shasum -a 256 "$file".*)
