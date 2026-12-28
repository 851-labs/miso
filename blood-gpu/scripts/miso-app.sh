#!/bin/sh
# Makes build/Miso.app from build/miso, for ./b app. It is signed for this Mac only: to give it to others takes a
# Developer ID and Apple's notarization.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
# By its SHA-1, so no other certificate is ever used.
found=0
signer=$(sh "$root/scripts/signing.sh" --find) || found=$?
case "$found" in
0) ;;
3)
    # Anybody can build and try it. One that is installed would lose what the person let the last one open.
    if [ "${1:-}" = --install ]; then
        echo "Not installed: this Mac has no certificate for Miso.app yet, so macOS would ask for every folder again" >&2
        echo "after each update. Run ./b signing once, then this again." >&2
        exit 1
    fi
    signer=-
    ;;
*) exit "$found" ;;
esac
version=$(cat "$root/apps/miso/VERSION")
new=$root/build/Miso.app
rm -rf "$new"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
cp "$root/build/miso" "$new/Contents/MacOS/miso"
cp "$root/../LICENSE" "$root/THIRD_PARTY_NOTICES.md" "$new/Contents/Resources/"
swift "$root/scripts/miso-icon.swift" "$root/build/Miso.iconset"
iconutil -c icns "$root/build/Miso.iconset" -o "$new/Contents/Resources/Miso.icns"
cat >"$new/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleExecutable</key><string>miso</string>
    <key>CFBundleIconFile</key><string>Miso</string>
    <key>CFBundleIdentifier</key><string>com.851labs.miso</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>Miso</string>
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
# The keychain is in the person's home, and b has one of its own.
sign() { HOME="${MISO_PERSON_HOME:-$HOME}" codesign --force --timestamp=none --sign "$signer" "$@"; }
# What is inside comes first: the signature of the app covers it.
find "$new/Contents" -type f -perm +111 ! -path "$new/Contents/MacOS/miso" | while IFS= read -r inner; do
    sign "$inner"
done
sign --identifier com.851labs.miso "$new"
codesign --verify --strict "$new"
if [ "$signer" = - ]; then
    echo "WARNING: build/Miso.app has no lasting signature, so macOS forgets what it may open with the next build." >&2
    echo "Run ./b signing once, then ./b app again." >&2
fi
echo "Made build/Miso.app $version"
if [ "${1:-}" != --install ]; then exit 0; fi
place=/Applications/Miso.app
if [ -d "$place" ]; then
    id=$(plutil -extract CFBundleIdentifier raw "$place/Contents/Info.plist" 2>/dev/null || true)
    if [ "$id" != com.851labs.miso ]; then echo "$place is another app, so it stays." >&2; exit 1; fi
fi
# In place before the old one goes. A Miso that is open keeps the version it began with.
rm -rf "$place.new" "$place.old"
ditto "$new" "$place.new"
if [ -d "$place" ]; then mv "$place" "$place.old"; fi
mv "$place.new" "$place"
rm -rf "$place.old"
echo "Installed $place"
