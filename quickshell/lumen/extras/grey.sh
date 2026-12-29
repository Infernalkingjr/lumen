#!/bin/bash
# grey.sh on|off SHADER KEEP: puts one of Lumen's grey shaders over the screen, or what was there before (written down in KEEP) back
now=$(hyprctl getoption -j decoration:screen_shader | jq -r '.str // ""'); [ "$now" = "[[EMPTY]]" ] && now=
# the path goes into Lua as a long string, where nothing in it can mean anything
put() { case $1 in *']==]'*) exit 1 ;; esac; hyprctl eval "hl.config({ decoration = { screen_shader = [==[$1]==] } })" >/dev/null; }
ours() { case $1 in */extras/grey.frag|*/extras/grey-half.frag) true ;; *) false ;; esac; }
if [ "$1" = on ]; then
    ours "$now" || { mkdir -p "${3%/*}"; printf '%s' "$now" > "$3"; }
    [ "$now" = "$2" ] || put "$2"
elif ours "$now"; then put "$(cat "$3" 2>/dev/null)"; fi
