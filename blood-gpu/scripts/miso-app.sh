#!/bin/sh
# Makes build/Miso.app from build/miso, for ./b app. It is signed for this Mac only: to give it to others takes a
# Developer ID and Apple's notarization.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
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
codesign --force --sign - "$new"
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
