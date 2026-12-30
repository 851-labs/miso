#!/bin/sh
# Makes an app of the Mac from what is built, for ./b app: build/NAME.app. It is signed for this Mac only. What
# others get is made as docs/RELEASES.md says.
# Usage: scripts/bundle.sh APP [--install | --programs]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-}
# `inside` are its programs in build/. The first is the app, and it looks for the others beside itself.
case "$app" in
blocks)
    name="Miso Blocks" id=com.dylanplayer.miso.blocks 
    # Its plugins, with what they start themselves.
    inside="miso_blocks miso_terminal shell.server git git.server file_explorer file_explorer.server"
    ;;
code)
    name="Miso Code" id=com.dylanplayer.miso.code inside="miso_code miso_code.server shell.server"
    ;;
text)
    name="Miso Text" id=com.dylanplayer.miso.text inside="miso_text miso_text.server"
    ;;
*) echo "Usage: ./b app [blocks | code | text] [--install]" >&2; exit 2 ;;
esac
# For ./b speed, which adds up their sizes.
if [ "${2:-}" = --programs ]; then echo "$inside"; exit 0; fi
main=${inside%% *}
version=$(cat "$root/apps/$app/VERSION")
case "${2:-}" in "" | --install) install=${2:-} ;; *) echo "Usage: ./b app [blocks | code | text] [--install]" >&2; exit 2 ;; esac
# By its SHA-1, so no other certificate is ever used.
found=0
signer=$(sh "$root/scripts/signing.sh" --find) || found=$?
case "$found" in
0) ;;
3)
    # Anybody can build and try it. One that is installed would lose what the person let the last one open.
    if [ -n "$install" ]; then
        echo "Not installed: this Mac has no certificate for $name.app yet, so macOS would ask for every folder again" >&2
        echo "after each update. Run ./b signing once, then this again." >&2
        exit 1
    fi
    signer=-
    ;;
*) exit "$found" ;;
esac
new=$root/build/$name.app
rm -rf "$new"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
for program in $inside; do cp "$root/build/$program" "$new/Contents/MacOS/$program"; done
cp "$root/../LICENSE" "$root/THIRD_PARTY_NOTICES.md" "$new/Contents/Resources/"
swift "$root/scripts/app-icon.swift" "$app" "$root/build/$app.iconset"
iconutil -c icns "$root/build/$app.iconset" -o "$new/Contents/Resources/AppIcon.icns"
cat >"$new/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleExecutable</key><string>$main</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$(git -C "$root" rev-list --count HEAD)</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>A program that you run in $name wants to control another app.</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF
plutil -lint -s "$new/Contents/Info.plist"
# The keychain is in the person's home, and b has one of its own.
team=$(sh "$root/scripts/signing.sh" --team)
HOME="${MISO_PERSON_HOME:-$HOME}" sh "$root/scripts/sign-app.sh" "$new" "$signer" "$team"
if [ "$signer" = - ]; then
    echo "WARNING: build/$name.app has no lasting signature, so macOS forgets what it may open with the next build." >&2
    echo "Run ./b signing once, then ./b app again." >&2
fi
echo "Made build/$name.app $version"
if [ -z "$install" ]; then exit 0; fi
place=/Applications/$name.app
id_of() { plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null || true; }
if [ -d "$place" ]; then
    there=$(id_of "$place")
    case "$there" in
    "$id") ;;
    *) echo "$place is another app, so it stays." >&2; exit 1 ;;
    esac
fi
# In place before the old one goes. One that is open keeps the version it began with.
rm -rf "$place.new" "$place.old"
ditto "$new" "$place.new"
if [ -d "$place" ]; then mv "$place" "$place.old"; fi
mv "$place.new" "$place"
rm -rf "$place.old"
echo "Installed $place"
