#!/bin/bash
# Lumen's login screen, for SDDM. It takes the wallpaper and colours Lumen has now.
#   bash install-login.sh                    install, or run again after changing the wallpaper
#   bash install-login.sh --picture FILE     with a picture of you
#   bash install-login.sh --undo             go back to the login screen from before
# If the login screen ever stays black: Ctrl+Alt+F3, log in there, and run it with --undo.
main() {
set -uo pipefail
self=$(readlink -f "$0"); undo=0; yes=0; picture=
while [ $# -gt 0 ]; do case $1 in --undo) undo=1 ;; --yes) yes=1 ;; --picture) picture=${2:-}; [ -n "$picture" ] || { echo "Which picture?"; exit 1; }; shift ;; *) echo "Unknown option: $1"; exit 1 ;; esac; shift; done
if [ "$EUID" -eq 0 ]; then
    [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] || { echo "Run it as yourself, without sudo"; exit 1; }
    exec sudo -H -u "$SUDO_USER" bash "$self" $([ $undo = 1 ] && echo --undo) ${picture:+--picture "$picture"}
fi
root=${LOGIN_ROOT:-}   # a pretend system, for testing
themes=$root/usr/share/sddm/themes; confd=$root/etc/sddm.conf.d; conf=$confd/zzzz-lumen-login.conf; name=lumen-login
die() { printf '\n\033[1;31mStopped: %s\033[0m\nYour login screen is the same as before.\n' "$*" >&2; exit 1; }
as_root() { if [ -n "$root" ]; then "$@"; else sudo "$@"; fi; }

if [ $undo = 1 ]; then
    # first the line that picks it, so SDDM never looks for a theme that's gone
    as_root rm -f "$conf" && as_root rm -rf "$themes/$name" || { echo "That didn't work"; exit 1; }
    echo "The login screen from before is back. You'll see it the next time you log out or restart."; exit 0
fi

L=${XDG_CONFIG_HOME:-$HOME/.config}/lumen
command -v sddm-greeter-qt6 >/dev/null || die "this needs SDDM 0.21 or newer, and it isn't here"
[ -n "$root" ] || [ "$(basename "$(readlink -f /etc/systemd/system/display-manager.service)")" = sddm.service ] || die "your login screen isn't SDDM"
for c in jq magick tar; do command -v $c >/dev/null || die "$c isn't installed"; done
[ -f "$L/current-theme.json" ] && [ -f "$L/state.json" ] || die "Lumen isn't set up here"
# SDDM reads these in order, /etc/sddm.conf last, and the last theme named wins
grep -qsE '^[[:space:]]*Current[[:space:]]*=[[:space:]]*[^[:space:]]' "$root/etc/sddm.conf" && die "/etc/sddm.conf picks a theme itself. Put a # before its Current= line, then run this again"
for f in "$confd"/*; do [ ! -e "$f" ] || [ "$f" = "$conf" ] || [[ ${f##*/} < ${conf##*/} ]] || die "$f would win over it"; done

work=$(mktemp -d) || die "no temporary folder"; trap 'rm -rf -- "${work:?}"' EXIT
n=$(grep -anm1 '^__LOGIN__$' "$self" | cut -d: -f1); tail -n +$((n + 1)) "$self" > "$work/payload"
[ "$(sha256sum < "$work/payload" | cut -d' ' -f1)" = "@SUM@" ] || die "the file is damaged, download it again"
tar -C "$work" -xJf "$work/payload" || die "couldn't unpack the file"
T=$work/theme; mkdir -p "$T/faces"

wall=$(jq -r '.wallpaper // empty' "$L/state.json"); [ -f "$wall" ] || die "can't find your wallpaper"
case ${wall,,} in *.mp4|*.webm|*.mkv|*.mov|*.m4v) ffmpeg -v error -ss 1 -i "$wall" -frames:v 1 "$work/frame.png" </dev/null || die "couldn't read your wallpaper"; wall=$work/frame.png ;; *.gif) wall="$wall[0]" ;; esac
magick "$wall" -auto-orient -resize '3024x1964^>' -strip -quality 92 "$T/background.jpg" &&
magick "$T/background.jpg" -resize '960x' -blur 0x14 -resize '1920x' -blur 0x4 -strip -quality 92 "$T/blurred.jpg" || die "couldn't read your wallpaper"

half=$([ "$(jq -r '.clock12 // false' "$L/settings.json" 2>/dev/null)" = true ] && echo true || echo false)
echo "@SUM@" > "$T/version"   # so Lumen can tell when there is a newer one
jq -er --arg h "$half" '
    def c(k): .[k] | if type == "string" and test("^#[0-9a-fA-F]{6}$") then . else error("bad colour " + k) end;
    "[General]", (["bg", "surface", "text", "subtext", "accent", "red", "yellow"][] as $k | "\($k)=\"\(c($k))\""),
    (.onAccent //= .bg | "accentFg=\"\(c("onAccent"))\""), "clock12=\($h)"' "$L/current-theme.json" > "$T/theme.conf" || die "couldn't read Lumen's colours"

# your picture, cut to a circle. Kept for the next time
face=$L/login-picture.png
if [ -z "$picture" ] && [ ! -f "$face" ] && [ $yes = 0 ] && [ -t 0 ]; then
    for f in "$HOME/.face" "$HOME/.face.icon"; do [ -f "$f" ] && picture=$f; done
    while [ -z "$picture" ]; do
        read -rp "A picture of you? Drag one in here, or press Enter for just your first letter: " picture || break
        picture=${picture%"${picture##*[! ]}"}; picture=${picture#[\'\"]}; picture=${picture%[\'\"]}; picture=${picture/#\~/$HOME}
        [ -n "$picture" ] || break
        magick identify "$picture[0]" >/dev/null 2>&1 || { echo "That isn't a picture I can open."; picture=; }
    done
fi
if [ -n "$picture" ]; then
    [ -f "$picture" ] || die "there's no picture at $picture"
    magick "$picture[0]" -auto-orient -resize '320x320^' -gravity center -extent 320x320 -alpha set \
        \( -size 320x320 xc:none -fill white -draw 'circle 159.5,159.5 159.5,0.5' \) -compose DstIn -composite -strip "PNG32:$face" || die "couldn't read that picture"
fi
[ -f "$face" ] && cp "$face" "$T/faces/$(id -un).png"

# try it, without showing it, before SDDM gets it
env -i PATH=/usr/local/bin:/usr/bin HOME="$work" LANG="${LANG:-C.UTF-8}" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
    timeout 5 sddm-greeter-qt6 --test-mode --theme "$T" > "$work/try" 2>&1
grep -q 'lumen-login is ready' "$work/try" || { tail -5 "$work/try" >&2; die "it doesn't run on this computer"; }

[ -n "$root" ] || { echo "Type your login password if it asks. You won't see it while you type."; sudo -v || die "your password is needed for this"; }
new=$themes/.$name.new
as_root rm -rf "$new" && as_root mkdir -p "$confd" "$new/fonts" "$new/faces" || die "couldn't write to $themes"
for f in $(cd "$T" && find . -type f -printf '%P\n'); do as_root install -m 644 "$T/$f" "$new/$f" || die "couldn't copy $f"; done
as_root chmod 755 "$new" "$new/fonts" "$new/faces"
as_root rm -rf "$themes/$name" && as_root mv "$new" "$themes/$name" || die "couldn't put it in place"
# no on-screen keyboard: it would open over the login screen
printf '# Lumen'"'"'s login screen. Delete this file to go back to the one before it.\n[General]\nInputMethod=\n\n[Theme]\nCurrent=%s\n' $name > "$work/conf"
as_root install -m 644 "$work/conf" "$conf" || die "couldn't write $conf"

echo; echo "Done. You'll see it the next time you log out or restart."
grep -qsE '^[[:space:]]*User[[:space:]]*=[[:space:]]*[^[:space:]]' "$root/etc/sddm.conf" $(ls "$confd"/*.conf | xargs -r grep -l '^\[Autologin\]' 2>/dev/null) && echo "This computer logs you in by itself when it starts, so there you'll only see it after logging out."
[ "$self" -ef "$L/install-login.sh" ] || cp -- "$self" "$L/install-login.sh"   # always in the same place, for --undo
echo "If it ever stays black: Ctrl+Alt+F3, log in there, and run: bash ~/.config/lumen/install-login.sh --undo"
exit 0
}
main "$@"; exit
__LOGIN__
