# Sourced by b and hot.sh with $root set: where the pinned compiler keeps its files, away from ~/.blood.
# Its cache has to be outside the checkout. All worktrees share it: each gets a store of its own by its path, and
# the compiled objects are common to all.
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$HOME/Library/Caches/miso-blood}"
# In GB. Above it Blood deletes whole stores, the oldest first, with all verdicts of their tests. Its own limit of 10 is
# less than the 14 that ./b test takes in one worktree, so there every run of it began with nothing.
export BLOOD_CACHE_MAX_GB="${BLOOD_CACHE_MAX_GB:-60}"
# An app that works with the files of the person finds their home here.
export MISO_PERSON_HOME="${MISO_PERSON_HOME:-$HOME}"
export HOME="$(cd "$root/.toolchain" && pwd -P)/home" BLOOD_TOOLCHAIN=local
# The test folders never go away, and while one gets other files it looks as if it had.
if [ -n "${MISO_IN_PLACE:-}" ]; then return 0; fi
# Blood never removes the store of a deleted worktree, which can be 14 GB. What builds leave in a folder that git has
# taken away is no workspace.
for origin in "$BLOOD_CACHE_DIR"/v1/ws/*/origin; do
    [ -f "$origin" ] || continue
    checkout=$(sed -n 's/.*"physical_path":"\([^"]*\)".*/\1/p' "$origin")
    if [ -n "$checkout" ] && [ ! -e "$checkout/workspace.blood" ]; then rm -rf "$(dirname "$origin")"; fi
done
