#!/bin/bash
# Rebuild the theme's colours and wallpaper from the current Lumen theme.
# Only writes into this project. Run install.sh again afterwards to use it.
#   ./update-look.sh [WALLPAPER]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
lumen=${LUMEN_CONFIG:-$HOME/.config/lumen}
colors=$lumen/current-theme.json
wall=${1:-$(jq -er .wallpaper "$lumen/state.json")}
[ -f "$wall" ] || { echo "No wallpaper at: $wall" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

jq -er '
    def c(k): .[k] | if type == "string" and test("^#[0-9a-fA-F]{6}$") then . else error("bad colour: " + k) end;
    "[General]", "background=background.jpg",
    (["bg", "surface", "text", "subtext", "accent", "red", "yellow"][] as $k | "\($k)=\"\(c($k))\""),
    (.onAccent //= .bg | "accentFg=\"\(c("onAccent"))\"")' "$colors" > "$tmp/theme.conf"

case ${wall,,} in
    *.mp4|*.webm|*.mkv|*.mov|*.gif) ffmpeg -v error -i "$wall" -frames:v 1 "$tmp/frame.png"; wall=$tmp/frame.png ;;
esac
# blurred here once, so the login screen has nothing to work out
magick "$wall" -auto-orient -resize 1920x1080^ -gravity center -extent 1920x1080 \
    -blur 0x18 -strip -quality 95 "$tmp/background.jpg"

install -m 644 "$tmp/theme.conf" "$tmp/background.jpg" "$here/theme/"
echo "Updated from $(jq -r .name "$colors"). To use it: sudo $here/install.sh"
