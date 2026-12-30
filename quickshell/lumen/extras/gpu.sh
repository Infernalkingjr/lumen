#!/bin/sh
# What each graphics card is doing, one a line. AMD: how busy in %. Intel: how long it slept so far, in ms, and the caller makes it a share.
# NVIDIA is only asked while it's awake: asking would wake it, and that costs a laptop its battery.
for c in "${LUMEN_DRM:-/sys/class/drm}"/card[0-9] "${LUMEN_DRM:-/sys/class/drm}"/card[0-9][0-9]; do
    [ -r "$c/device/vendor" ] || continue
    read -r v < "$c/device/vendor"; s=active; [ -r "$c/device/power/runtime_status" ] && read -r s < "$c/device/power/runtime_status"
    case $v in
    0x1002) [ "$s" = suspended ] && echo "amd asleep" || { [ -r "$c/device/gpu_busy_percent" ] && echo "amd $(cat "$c/device/gpu_busy_percent")"; } ;;
    0x8086) n=$(cat "$c/gt/gt0/rc6_residency_ms" 2>/dev/null || cat "$c/device/tile0/gt0/gtidle/idle_residency_ms" 2>/dev/null) && echo "intel $n $(date +%s%3N)" ;;
    0x10de) [ "$s" = suspended ] && echo "nvidia asleep" || { command -v nvidia-smi >/dev/null && echo "nvidia $(timeout 4 nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -1)"; } ;;
    esac
done
