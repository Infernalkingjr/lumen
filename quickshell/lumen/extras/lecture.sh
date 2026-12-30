#!/bin/bash
# lecture.sh FILE: records the microphone into FILE (small, made for voices) until it's told to stop
set -u; umask 077; mkdir -p "${1%/*}" || exit 1; [ -e "$1" ] && exit 1
raw=(); pw-record --help 2>&1 | grep -q -- --raw && raw=(--raw)
exec 3< <(exec pw-record "${raw[@]}" --rate 48000 --channels 1 --format s16 - 2>/dev/null); mic=$!
# only the microphone is stopped: what it already heard still gets written
trap 'kill -INT $mic 2>/dev/null' INT TERM HUP
ffmpeg -nostdin -v error -f s16le -ar 48000 -ac 1 -i pipe:3 -c:a libopus -b:a 32k -application voip -flush_packets 1 "$1" 3<&3 & out=$!
exec 3<&-
while kill -0 $out 2>/dev/null; do wait $out; done
[ -s "$1" ]
