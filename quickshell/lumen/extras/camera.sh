#!/bin/sh
# For Watch.qml, reading only.
#   camera.sh watch   a file for each driver that says if a camera is open ("0": no), or "-" if a camera's driver has none
#   camera.sh who     the programs that have a camera open
#   camera.sh casts   programs that record the screen without asking the portal
sys=${LUMEN_CAM_SYS:-/sys/class/video4linux} dev=${LUMEN_CAM_DEV:-/dev}
cams() { for d in "$sys"/video*; do [ -e "$d" ] || continue; case $(readlink -f "$d") in */virtual/*) ;; *) echo "$d" ;; esac; done; }
case $1 in
watch) for d in $(cams); do f=$(readlink -f "$d/device/driver/module")/refcnt; [ -r "$f" ] && echo "$f" || echo -; done | sort -u ;;
who)
    ours=" $(cams | sed 's|.*/||' | tr '\n' ' ')"
    find /proc/[0-9]*/fd -maxdepth 1 -lname "$dev/video*" -printf '%p %l\n' 2>/dev/null | while read -r at to; do
        case $ours in *" ${to##*/} "*) p=${at#/proc/}; cat "/proc/${p%%/*}/comm" ;; esac
    done 2>/dev/null | sort -u ;;
casts) cat /proc/[0-9]*/comm 2>/dev/null | grep -xE 'wf-recorder|wl-screenrec|obs|gpu-screen-reco|wayvnc|sunshine|kooha|wl-mirror' | sort -u ;;
esac
