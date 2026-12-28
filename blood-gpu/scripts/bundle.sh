#!/bin/sh
# Makes an app of the Mac from what is built, for ./b app: build/NAME.app. It is signed for this Mac only: to give it to
# others takes a Developer ID and Apple's notarization.
# Usage: scripts/bundle.sh APP [--install]
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-}
# `inside` are its programs in build/. The first is the app, and it looks for the others beside itself.
case "$app" in
multiplexer)
    name="Miso Multiplexer" id=com.dylanplayer.miso.multiplexer inside=multiplexer
    version=$(cat "$root/apps/multiplexer/VERSION")
    ;;
agents)
    name=Miso id=com.dylanplayer.miso.agents inside="agents agents.server"
    version=$(plutil -extract version raw "$root/apps/agents/miso.json")
    ;;
*) echo "Usage: ./b app [agents | multiplexer] [--install]" >&2; exit 2 ;;
esac
case "${2:-}" in "" | --install) install=${2:-} ;; *) echo "Usage: ./b app [agents | multiplexer] [--install]" >&2; exit 2 ;; esac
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
swift "$root/scripts/icon-$app.swift" "$root/build/$app.iconset"
iconutil -c icns "$root/build/$app.iconset" -o "$new/Contents/Resources/AppIcon.icns"
cat >"$new/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleExecutable</key><string>$app</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$(git -C "$root" rev-list --count HEAD)</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF
plutil -lint -s "$new/Contents/Info.plist"
# The keychain is in the person's home, and b has one of its own. With the certificate of our team, macOS knows the app
# by the team, so it stays the same app when the certificate is renewed or is one of another kind.
team=$(sh "$root/scripts/signing.sh" --team)
sign() {
    as=$1
    shift
    if [ -n "$team" ]; then
        rule="designated => anchor apple generic and identifier \"$as\" and certificate leaf[subject.OU] = \"$team\""
        set -- "-r=$rule" "$@"
    fi
    HOME="${MISO_PERSON_HOME:-$HOME}" codesign --force --timestamp=none --sign "$signer" --identifier "$as" "$@"
}
# What is inside comes first: the signature of the app covers it.
for program in $inside; do
    if [ "$program" != "$app" ]; then sign "$id.${program##*.}" "$new/Contents/MacOS/$program"; fi
done
sign "$id" "$new"
codesign --verify --deep --strict "$new"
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
    case "$app $there" in
    "$app $id") ;;
    "agents com.851labs.miso")
        # The multiplexer, from when it was called Miso. It goes only when the new one is there.
        if [ "$(id_of "/Applications/Miso Multiplexer.app")" != com.dylanplayer.miso.multiplexer ]; then
            echo "$place is still the multiplexer, so it stays. Run ./b app multiplexer --install first." >&2
            exit 1
        fi
        ;;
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
