# What the scripts here know of an app, for `. scripts/release/apps.sh`. Set `root` and `app` before.
case "$app" in
code) name="Miso Code" source=apps/code/shared/conversation/service.blood ;;
text) name="Miso Text" source=apps/text/client/state.blood ;;
*) echo "There are releases of code and text, and not of \"$app\"" >&2; exit 2 ;;
esac
version=$(cat "$root/apps/$app/VERSION")
echo "$version" | grep -Eqx '(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}' || { echo "$version is no version" >&2; exit 1; }
# The app compares its own number with those of the releases.
inside=$(sed -n 's/^pub const \(APP_\)\{0,1\}VERSION: str = "\(.*\)"$/\2/p' "$root/$source")
[ "$inside" = "$version" ] || { echo "$source says $inside, and apps/$app/VERSION $version" >&2; exit 1; }
# `updates.App.file_name` looks for this name.
file_of() { echo "$(echo "$name" | tr ' ' '-')-$1"; }
