#!/bin/sh
# Finds the certificate to sign our apps with, for ./b signing. macOS remembers what an app may open by who signed it.
# Without a certificate every build is a new app to it, and it asks for each folder again.
#
# The one of our Apple developer team comes first. A Mac without it gets one of its own: self-signed, in the login
# keychain, and nothing is made to trust it. Only codesign may use its key, and the key can't be exported. When there
# is one already, nothing changes. `--find` prints its SHA-1 and makes nothing: it ends with 3 when there is none.
# `--team` prints our team if the certificate is from it, and nothing otherwise.
set -eu
name="Miso Local Development"
team=C4M7D4G7LG
# b has a home of its own for the compiler. The keychain is in the person's.
export HOME="${MISO_PERSON_HOME:-$HOME}"
keychain=$HOME/Library/Keychains/login.keychain-db

# The certificates of that name which have their key here. Nobody trusts them, so this can't ask for the valid ones.
find_ours() {
    if [ ! -f "$keychain" ]; then return 0; fi
    security find-identity -p codesigning "$keychain" | sed -n "s/^ *[0-9]*) \([0-9A-F]\{40\}\) \"$name\".*/\1/p" | sort -u
}

# The valid one of our team: what is for giving apps to others comes before what is for development.
find_team() {
    for kind in "Developer ID Application" "Apple Development"; do
        security find-identity -v -p codesigning | sed -n "s/^ *[0-9]*) \([0-9A-F]\{40\}\) \"\($kind: .*\)\".*/\1 \2/p" |
            while read -r sha title; do
                about=$(security find-certificate -c "$title" -p | /usr/bin/openssl x509 -noout -subject)
                case "$about" in *"OU=$team"* | *"OU = $team"*) echo "$sha" ;; esac
            done
    done | head -1
}

apple=$(find_team)
if [ "${1:-}" = --team ]; then
    if [ -n "$apple" ]; then echo "$team"; fi
    exit 0
fi
if [ -n "$apple" ]; then
    if [ "${1:-}" = --find ]; then echo "$apple"; else echo "The certificate of the team $team is there: $apple"; fi
    exit 0
fi
found=$(find_ours)
if [ "$(printf '%s\n' "$found" | wc -l)" -gt 1 ]; then
    echo "There is more than one \"$name\" in the login keychain. Keep one, in Keychain Access." >&2
    exit 1
fi
if [ "${1:-}" = --find ]; then
    if [ -z "$found" ]; then exit 3; fi
    echo "$found"
    exit 0
fi
if [ $# -gt 0 ]; then echo "Usage: ./b signing" >&2; exit 2; fi
if [ -n "$found" ]; then echo "\"$name\" is there already: $found"; exit 0; fi
if [ ! -f "$keychain" ]; then echo "There is no login keychain at $keychain" >&2; exit 1; fi
# A second one of the same name would only confuse.
if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
    echo "The login keychain has \"$name\" without its key. Delete it in Keychain Access, then run this again." >&2
    exit 1
fi

umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
cat >"$work/about.cnf" <<END
[req]
distinguished_name = who
x509_extensions = what
prompt = no
[who]
CN = $name
[what]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
END
# The one of macOS: what others write, `security` can't always read. A new certificate is a new app to macOS, so it
# lasts 20 years.
openssl=/usr/bin/openssl
"$openssl" req -x509 -newkey rsa:2048 -nodes -sha256 -days 7300 -config "$work/about.cnf" \
    -keyout "$work/key.pem" -out "$work/certificate.pem" 2>"$work/errors.txt" || { cat "$work/errors.txt" >&2; exit 1; }
# `security` takes no such file without a password. This one lasts as long as the folder.
"$openssl" rand -hex 24 >"$work/password"
"$openssl" pkcs12 -export -name "$name" -inkey "$work/key.pem" -in "$work/certificate.pem" \
    -passout "file:$work/password" -out "$work/both.p12"
security import "$work/both.p12" -k "$keychain" -f pkcs12 -P "$(cat "$work/password")" -x -T /usr/bin/codesign >/dev/null
found=$(find_ours)
if [ -z "$found" ]; then echo "The certificate went into the keychain, but codesign can't find it there." >&2; exit 1; fi
echo "Made \"$name\" in the login keychain: $found"
echo "The first time it signs, macOS can ask whether codesign may use the key."
