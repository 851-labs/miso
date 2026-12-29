#!/bin/sh
# Builds Miso on Linux, puts it into /opt/miso, and gives this person launchers for it and for its made-up chats. Run it
# again to bring it up to date. It asks for sudo only to write into /opt.
# Before the first time: Clang 19, the packages that `pkg/ui/README.md` names, Zenity, patchelf, and wgpu-native in /usr/local.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
to=/opt/miso
launchers=${XDG_DATA_HOME:-$HOME/.local/share}/applications
wgpu=/usr/local/lib/libwgpu_native.so
if [ "$(uname -s)" != Linux ]; then echo "This installs Miso on Linux. On a Mac run ./b app build-app --install" >&2; exit 2; fi
if [ ! -f "$wgpu" ]; then echo "$wgpu is missing: see pkg/ui/README.md" >&2; exit 1; fi
if ! command -v patchelf >/dev/null; then echo "patchelf is missing: install it with the package manager" >&2; exit 1; fi

cd "$root"
blood=$(sh scripts/toolchain.sh)
. scripts/compiler-env.sh
mkdir -p build/linux
for program in build_app build_app.server; do "$blood" build "$program.main" -o "build/linux/$program"; done
# The app finds the library beside itself.
patchelf --set-rpath '$ORIGIN' build/linux/build_app

sudo mkdir -p "$to"
# A program that runs keeps its old file, since each new one takes the name only once it is whole.
for file in build/linux/build_app build/linux/build_app.server "$wgpu" "$here/miso.png"; do
    name=$(basename "$file")
    sudo cp -L "$file" "$to/.$name.new"
    sudo chmod a+r "$to/.$name.new"
    sudo mv "$to/.$name.new" "$to/$name"
done

# Usage: launcher FILE NAME COMMENT ARGUMENTS CLASS
launcher() {
    cat > "$launchers/$1.desktop" <<END
[Desktop Entry]
Type=Application
Name=$2
Comment=$3
Exec=$to/build_app$4
Icon=$to/miso.png
Categories=Development;
Terminal=false
$5
END
}
mkdir -p "$launchers"
launcher miso "Miso" "Talk to coding agents" "" "StartupWMClass=build_app"
launcher miso-samples "Miso Samples" "Miso with made-up chats" " --samples" "NoDisplay=false"
echo "Miso is in $to. Close it and open it again to use the new one."
