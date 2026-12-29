# The Omarchy part of install-lumen.sh, read in by build.sh. Omarchy keeps its login screen, updates and settings:
# Lumen only takes the place of its shell (bar, menus, notifications, lock).
om=${OMARCHY_PATH:-/usr/share/omarchy}
line='pcall(require, "hypr.lumen_omarchy") -- added by install-lumen.sh'
colours_line='include=~/.config/foot/lumen-colors.ini'
hook=$C/omarchy/hooks/post-update.d/lumen.hook
theirs=(hypr/hypridle.conf hypr/hyprlock.conf hypr/lumen.lua hypr/lumen_omarchy.lua foot/lumen-colors.ini quickshell/lumen lumen gtk-3.0/settings.ini gtk-3.0/gtk.css gtk-4.0/gtk.css)
looks=(gtk-theme color-scheme icon-theme cursor-theme)
inside() { [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; }
unhook() {
    grep -vxF -- "$line" "$C/hypr/hyprland.lua" > "$keep/hyprland.lua"; cat "$keep/hyprland.lua" > "$C/hypr/hyprland.lua"
    [ -f "$keep/foot-line" ] && { grep -vxF -- "$colours_line" "$C/foot/foot.ini" > "$keep/foot.ini"; cat "$keep/foot.ini" > "$C/foot/foot.ini"; }
    rm -f -- "$hook" "$keep/hyprland.lua" "$keep/foot.ini" "$keep/foot-line"
}

omarchy_undo() {
    [ -d "$keep/before" ] || die "Lumen wasn't installed with this script"
    ask "Remove Lumen and go back to Omarchy's own shell?" || exit 0
    unhook
    # its own cursor and browser colour go first, while Lumen is still there to undo them
    if inside; then "$HOME/.local/bin/lumen-omarchy" stop >> "$log" 2>&1; else "$HOME/.local/bin/lumen" reset >> "$log" 2>&1; fi
    for f in "${theirs[@]}"; do
        # moved, not deleted: there can be things of yours in it
        [ -e "$C/$f" ] && mkdir -p "$(dirname "$keep/after/$f")" && mv "$C/$f" "$keep/after/$f"
        [ -e "$keep/before/$f" ] && mkdir -p "$(dirname "$C/$f")" && cp -a "$keep/before/$f" "$C/$f"
    done
    if inside && [ -z "${LUMEN_SANDBOX:-}" ]; then
        while IFS='=' read -r k v; do [ -n "$v" ] && gsettings set org.gnome.desktop.interface "$k" "$v"; done < "$keep/looks"
    fi
    drop_more
    rm -f -- "$HOME"/.local/bin/{lumen,lumen-do,lumen-cursor,lumen-update,lumen-ask,lumen-forum,lumen-settings,lumen-files,lumen-sys,lumen-lock,lumen-omarchy,lumen-map} "$HOME/.local/share/applications/lumen-map.desktop"; rm -rf -- "$HOME/.local/share/lumen-files"
    inside && hyprctl reload >> "$log" 2>&1
    mv "$keep" "$keep-undone-$(date +%s)"
    say "Done, Omarchy's shell is back. The programs it installed are still there, they do no harm."
    exit 0
}

omarchy_install() {
    [ -e "$C/hypr/lumen_rice.lua" ] && die "Lumen is already here, put in through Rice Bowl. Nothing was changed"
    [ -f "$om/default/hypr/bootstrap.lua" ] && grep -qs 'bootstrap.lua' "$C/hypr/hyprland.lua" \
        || die "this needs Omarchy 4 with its normal hyprland.lua. Run: omarchy update"
    cat <<'T'

  Lumen

  This puts Lumen in place of Omarchy's bar, menus, notifications and lock screen.
  Omarchy itself stays: its updates, login screen, apps and your own settings.
  To take it off again:  bash install-lumen.sh --undo

T
    ask "Start?" || exit 0
    unpack

    say "1/3  Installing programs"
    pkgs=("${common[@]}" "${nice[@]}")
    colours || pkgs+=(python-pip gcc)   # to build the colour maker
    mapfile -t need < <(pacman -T "${pkgs[@]}")
    if [ ${#need[@]} -gt 0 ]; then
        echo "Needs: ${need[*]}"; echo "Type your login password if it asks. You won't see it while you type."
        root
        # only what's missing: updating is for omarchy update
        sudo pacman -S --needed --noconfirm "${need[@]}" 2>&1 | tee -a "$log"
        [ "${PIPESTATUS[0]}" = 0 ] || die "the programs didn't install. Nothing else was changed. Run omarchy update, then try this again"
    fi

    say "2/3  Setting up Lumen"
    colour_maker
    if [ ! -d "$keep/before" ]; then   # what was there before Lumen, kept once
        rm -rf -- "$keep/before.new"; mkdir -p "$keep/before.new"
        for f in "${theirs[@]}"; do [ -e "$C/$f" ] && mkdir -p "$(dirname "$keep/before.new/$f")" && { cp -a "$C/$f" "$keep/before.new/$f" || die "couldn't back up $f"; }; done
        for k in "${looks[@]}"; do echo "$k=$(gsettings get org.gnome.desktop.interface "$k" 2>/dev/null)"; done > "$keep/looks"
        mv "$keep/before.new" "$keep/before"
    fi
    copy_lumen
    # a Python from mise doesn't have the colour maker
    sed -i '1s|.*|#!/usr/bin/python3|' "$HOME"/.local/bin/{lumen,lumen-cursor}
    install -m 755 "$L/omarchy/lumen-omarchy" "$HOME/.local/bin/" && cp "$L/omarchy/lumen_omarchy.lua" "$L/config/hypr/hypridle.conf" "$C/hypr/" || die "couldn't copy Lumen"
    first_look

    # Hyprland's checker crashes on Omarchy's own config, so it only gets the part that's new
    printf 'dofile("%s/default/hypr/bootstrap.lua")\nrequire("default.hypr.helpers")\nrequire("hypr.lumen_omarchy")\n' "$om" > "$work/new.lua"
    errors() { hyprctl configerrors 2>/dev/null | grep -v '^[[:space:]]*$'; }
    before=; inside && before=$(errors)
    check_hypr "$work/new.lua" || die "Hyprland doesn't like Lumen's keys. Omarchy works as before"
    if [ -f "$C/foot/foot.ini" ] && ! grep -qxF "$colours_line" "$C/foot/foot.ini" && grep -q '^include=.*omarchy/current/theme' "$C/foot/foot.ini"; then
        touch "$keep/foot-line"; sed -i "/^include=.*omarchy\/current\/theme/a $colours_line" "$C/foot/foot.ini"
    fi
    grep -qxF -- "$line" "$C/hypr/hyprland.lua" || printf '%s\n' "$line" >> "$C/hypr/hyprland.lua"
    mkdir -p "$(dirname "$hook")"; printf '#!/bin/bash\n# Lumen again, if the update started Omarchy'"'"'s shell\n[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && "$HOME/.local/bin/lumen-omarchy" start\n' > "$hook"

    say "3/3  Starting Lumen"
    if inside; then
        hyprctl reload >> "$log" 2>&1; sleep 1
        now=$(errors)
        if [ "$now" != "$before" ]; then echo "$now" >> "$log"; unhook; hyprctl reload >> "$log" 2>&1; die "Hyprland doesn't like the new settings, so they're out again. Omarchy works as before"; fi
        timeout 30 quickshell kill -c lumen --any-display >> "$log" 2>&1   # an older Lumen, if this is an update
        "$HOME/.local/bin/lumen-omarchy" start >> "$log" 2>&1 || die "Lumen didn't start, so Omarchy's shell is still there. To clean up: bash install-lumen.sh --undo"
        echo "  Lumen is running."
    else echo "  Log in to the desktop to see it."; fi
    offer_more
    cat <<'T'
    Super+Space     apps               Super+Ctrl+A    control centre
    Super+Ctrl+T    themes             Super+Ctrl+W    wallpapers
    Super+K         every shortcut     Super+Escape    power menu
  The other keys are still Omarchy's.
T
    exit 0
}
