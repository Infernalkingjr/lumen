#!/bin/bash
# read.sh on|off SHADER KEEP [grey]: puts reading mode's shader over the screen, or what was there before back. That can be bedtime's grey, which only comes back while it's still bedtime
now=$(hyprctl getoption -j decoration:screen_shader | jq -r '.str // ""'); [ "$now" = "[[EMPTY]]" ] && now=
put() { case $1 in *']==]'*) exit 1 ;; esac; hyprctl eval "hl.config({ decoration = { screen_shader = [==[$1]==] } })" >/dev/null; }
if [ "$1" = on ]; then
    case $now in */extras/read.frag) ;; *) mkdir -p "${3%/*}"; printf '%s' "$now" > "$3" ;; esac
    [ "$now" = "$2" ] || put "$2"
else case $now in */extras/read.frag)
    was=$(cat "$3" 2>/dev/null)
    case $was in */extras/grey*.frag) [ "${4:-}" = grey ] || was=$(cat "${3%/*}/shader-before" 2>/dev/null) ;; esac
    put "$was" ;;
esac; fi
