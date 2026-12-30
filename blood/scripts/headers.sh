#!/bin/sh
# Writes the headers that C and Metal share with Blood: ./b headers. Expects the compiler in $1.
#
# It builds a copy without any C and Objective-C: that includes these headers, so it may not compile until
# they are new.
set -eu
blood=$1
root=$PWD
work="$root/build/headers"
mkdir -p "$work/headers"
rsync -a --delete --delete-excluded --exclude '*_tests.blood' --exclude '*.png' pkg apps "$work/"
find "$work/pkg" "$work/apps" -name package.blood -exec sed -i '' -e '/^ *c_sources:/d' -e 's/c_sources: \[[^]]*\],* *//' -e '/^ *test_deps: \[.*\]$/d' {} +
sed 's|^    members: \[|    members: ["headers",|' workspace.blood >"$work/workspace.blood"
cat >"$work/headers/package.blood" <<'END'
Package {
    name: "headers"
    entry: "headers.main"
    caps: [.Clock, .Env, .Fs, .Net, .Process, .Scheduler, .Stdio]
    deps: [
        Dep { name: "ui", allow_ffi: true }, Dep { name: "kit", allow_ffi: true }
        Dep { name: "disk", allow_ffi: true, caps: [.Fs] }
        Dep { name: "miso_code.server.changes", allow_ffi: true, caps: [.Clock, .Fs, .Process] }
        Dep { name: "miso_code.server.images", allow_ffi: true, caps: [.Fs] }
        Dep { name: "miso_text.server.project", allow_ffi: true, caps: [.Clock, .Env, .Fs, .Process, .Scheduler] }
        Dep { name: "file_explorer.server.browser.mac", allow_ffi: true, caps: [.Fs] }
    ]
}
END
cat >"$work/headers/main.blood" <<'END'
namespace headers

fn main() needs { std.sys.Fs } fails { std.sys.IoError } {
    std.sys.write_text("ui_host_abi_gen.h", ui.host_abi_c_header())?
    std.sys.write_text("ui_types.h", ui.engine.abi_c_header())?
    std.sys.write_text("ui_types.metal.inc", ui.engine.abi_metal_header())?
    std.sys.write_text("kit.h", kit.records_c_header())?
    std.sys.write_text("changes.h", miso_code.server.changes.records_c_header())?
    std.sys.write_text("disk.h", disk.records_c_header())?
    std.sys.write_text("images.h", miso_code.server.images.records_c_header())?
    std.sys.write_text("project.h", miso_text.server.project.records_c_header())?
    std.sys.write_text("files.h", file_explorer.server.browser.mac.records_c_header())?
}
END
cd "$work"
# The engine takes a few packages from Blood.
"$blood" pkg lock >/dev/null
"$blood" run --release headers.main
put() {
    if cmp -s "$1" "$root/$2"; then return; fi
    cp "$1" "$root/$2"
    echo "wrote $2"
}
put ui_host_abi_gen.h pkg/ui/ui_host_abi_gen.h
put ui_types.h pkg/ui/mac/ui_types.h
put ui_types.metal.inc pkg/ui/mac/ui_types.metal.inc
put kit.h pkg/kit/pickers/records_gen.h
put changes.h apps/code/server/changes/records_gen.h
put disk.h pkg/disk/records_gen.h
put images.h apps/code/server/images/records_gen.h
put project.h apps/text/server/project/records_gen.h
put files.h apps/blocks/plugins/file-explorer/server/browser/mac/records_gen.h
echo "ok: headers"
