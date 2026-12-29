# Sourced by b and hot.sh with $root set: where the pinned compiler keeps its files, away from ~/.blood.
# Its cache has to be outside the checkout. All worktrees share it: each gets a store of its own by its path, and
# the compiled objects are common to all and trimmed to 10 GB.
case "$(uname -s)" in Darwin) caches=$HOME/Library/Caches ;; *) caches=${XDG_CACHE_HOME:-$HOME/.cache} ;; esac
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$caches/miso-blood}"
# An app that works with the files of the person finds their home here.
export MISO_PERSON_HOME="${MISO_PERSON_HOME:-$HOME}"
export HOME="$(cd "$root/.toolchain" && pwd -P)/home" BLOOD_TOOLCHAIN=local
# Blood never removes the store of a deleted worktree, which is about a gigabyte.
for origin in "$BLOOD_CACHE_DIR"/v1/ws/*/origin; do
    [ -f "$origin" ] || continue
    checkout=$(sed -n 's/.*"physical_path":"\([^"]*\)".*/\1/p' "$origin")
    if [ -n "$checkout" ] && [ ! -e "$checkout" ]; then rm -rf "$(dirname "$origin")"; fi
done
