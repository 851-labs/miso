#!/bin/sh
# Makes an app of the Mac from what is built, for ./b app: build/NAME.app. It is signed for this Mac only. What
# others get is made as docs/RELEASES.md says.
# Usage: scripts/bundle.sh APP [--install | --programs | --dev WORKTREE]
# With --dev it is the copy of this worktree for ./b dev, from the programs in build/dev/APP. All copies of an app
# have one id and one signer, so what macOS lets one of them open it lets every later one open too.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-}
web_pages=""
# `inside` are its programs in build/. The first is the app, and it looks for the others beside itself.
case "$app" in
blocks)
    name="Miso Blocks" id=com.dylanplayer.miso.blocks 
    # Its plugins, with what they start themselves.
    inside="miso_blocks miso_terminal shell.server git git.server file_explorer file_explorer.server"
    ;;
code)
    name="Miso Code" id=com.dylanplayer.miso.code inside="miso_code miso_code.server shell.server"
    # Its tabs show pages of the web, also over plain http, as from a server on this Mac. That holds for pages alone.
    web_pages=1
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
programs=$root/build new=$root/build/$name.app icon=$root/build/$app.icns worktree=""
case "${2:-}" in
"" | --install) install=${2:-} ;;
--dev)
    install="" worktree=${3:?} programs=$root/build/dev/$app icon=$root/build/dev/$app.icns
    name="$name ($worktree)" id=$id.dev new=$root/build/dev/new/$name.app
    ;;
*) echo "Usage: ./b app [blocks | code | text] [--install]" >&2; exit 2 ;;
esac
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
rm -rf "$new"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
for program in $inside; do cp "$programs/$program" "$new/Contents/MacOS/$program"; done
cp "$root/../LICENSE" "$root/THIRD_PARTY_NOTICES.md" "$new/Contents/Resources/"
# Drawing it takes seconds, so a copy for ./b dev keeps its own.
newer=$(find "$root/scripts" -name 'app-icon*.swift' -newer "$icon" 2>/dev/null) || newer=all
if [ -z "$worktree" ] || [ -n "$newer" ]; then
    swift "$root/scripts/app-icon.swift" "$app" "${icon%.icns}.iconset"
    if [ -n "$worktree" ]; then swift "$root/scripts/app-icon-dev.swift" "${icon%.icns}.iconset" "$worktree"; fi
    iconutil -c icns "${icon%.icns}.iconset" -o "$icon"
fi
cp "$icon" "$new/Contents/Resources/AppIcon.icns"
# The name of a folder can have what XML can't.
xml_name=$(printf '%s' "$name" | sed 's/&/\&amp;/g; s/</\&lt;/g')
xml_worktree=$(printf '%s' "$worktree" | sed 's/&/\&amp;/g; s/</\&lt;/g')
cat >"$new/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>$xml_name</string>
    <key>CFBundleExecutable</key><string>$main</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>$xml_name</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$(git -C "$root" rev-list --count HEAD)</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    ${worktree:+<key>MisoWorktree</key><string>$xml_worktree</string>}
    <key>NSAppleEventsUsageDescription</key>
    <string>A program that you run in $xml_name wants to control another app.</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    ${web_pages:+<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/></dict>}
</dict>
</plist>
EOF
plutil -lint -s "$new/Contents/Info.plist"
# The keychain is in the person's home, and b has one of its own.
team=$(sh "$root/scripts/signing.sh" --team)
HOME="${MISO_PERSON_HOME:-$HOME}" sh "$root/scripts/sign-app.sh" "$new" "$signer" "$team"
if [ -n "$worktree" ]; then exit 0; fi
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
