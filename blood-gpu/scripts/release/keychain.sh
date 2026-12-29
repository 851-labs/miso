#!/bin/sh
# For the runner that signs: puts the certificate into a keychain of its own in FOLDER, with the key for notarization
# beside it. It says nothing secret. APPLE_CERTIFICATE_BASE64, APPLE_CERTIFICATE_PASSWORD and APPLE_API_KEY_BASE64 come
# from the environment. See docs/RELEASES.md.
# Usage: scripts/release/keychain.sh FOLDER
set -eu
umask 077
folder=${1:?}
mkdir -p "$folder"
keychain=$folder/signing.keychain-db
printf '%s' "$APPLE_CERTIFICATE_BASE64" | base64 -D >"$folder/certificate.p12"
printf '%s' "$APPLE_API_KEY_BASE64" | base64 -D >"$folder/notary.p8"
grep -q 'BEGIN PRIVATE KEY' "$folder/notary.p8" || { echo "APPLE_API_KEY_BASE64 is no key" >&2; exit 1; }
password=$(uuidgen)
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 7200 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$folder/certificate.p12" -k "$keychain" -f pkcs12 -P "$APPLE_CERTIFICATE_PASSWORD" \
    -T /usr/bin/codesign >/dev/null
rm "${folder:?}/certificate.p12"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
# codesign looks only in the keychains of the list.
security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
