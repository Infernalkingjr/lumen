# The Omarchy part of install-lumen.sh, read in by build.sh. Omarchy keeps its updates and settings, and its login screen unless you ask:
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

# ---- the login screen, only for who wants it. Omarchy had SDDM up to 4.5 and has greetd since 4.6. Lumen's is put in
# for both at once (greeter/setup), so it's still there after an update from one to the other
login_setup=${DESTDIR:-}/usr/local/lib/lumen-login/setup
login_on() {
    [ -n "$work" ] || unpack
    local t=$work/login/theme has; has=$(bash "$L/greeter/setup" status)
    case ${has% *} in sddm|greetd) ;; *) die "your login screen isn't Omarchy's, so it stays as it is" ;; esac
    [ -f "$C/lumen/current-theme.json" ] && [ -f "$C/lumen/state.json" ] || die "Lumen isn't set up here"
    if [ -f "${DESTDIR:-}/etc/sddm.conf.d/zzzz-lumen-login.conf" ] && [ -f "${DESTDIR:-}/usr/share/sddm/themes/lumen-login/Main.qml" ]; then
        t=${DESTDIR:-}/usr/share/sddm/themes/lumen-login   # the one from install-login.sh, with your picture in it
    else
        mkdir -p "$t" && cp "$L"/sddm/* "$t/" && mv "$t/update-look.sh" "$work/login/" && LUMEN_CONFIG=$C/lumen bash "$work/login/update-look.sh" >> "$log" 2>&1 || die "couldn't make the login screen. Yours wasn't changed"
    fi
    echo "Type your login password if it asks. You won't see it while you type."
    root; sudo bash "$L/greeter/setup" install "$t" 2>&1 | tee -a "$log"
    [ "${PIPESTATUS[0]}" = 0 ] || die "couldn't put the login screen in"
    if [ "${has% *}" = greetd ]; then echo "  You'll see it after a restart."; else echo "  You'll see it the next time you log out or restart."; fi
    grep -qs '^\[initial_session\]' "${DESTDIR:-}/etc/greetd/config.toml" && echo "  This computer logs you in by itself when it starts, so there you'll only see it after logging out."
    cat <<'T'
  If it doesn't start, Omarchy's own comes instead. If the screen ever stays black: Ctrl+Alt+F3, log in there, then
    sudo /usr/local/lib/lumen-login/setup remove && sudo reboot
T
}
login_off() { [ -f "$login_setup" ] || return 0; root; sudo bash "$login_setup" remove >> "$log" 2>&1 || die "couldn't take the login screen out"; }
login_only() {
    if [ $login = off ]; then
        [ -f "$login_setup" ] || die "Lumen's login screen isn't in"
        login_off; say "Done. The login screen from before is back after a restart."; exit 0
    fi
    say "Lumen's login screen"; login_on; exit 0
}
offer_login() {   # asked once, and again when it's in, because it can't follow the wallpaper by itself
    [ $yes = 1 ] && return; local r q="Lumen's login screen too? [y/N] "
    if [ -f "$login_setup" ]; then q="Give the login screen the wallpaper and colours you have now? [y/N] "; elif [ -e "$keep/login-asked" ]; then return; fi
    touch "$keep/login-asked"; read -rp "$q" r </dev/tty
    [[ $r =~ ^[Yy] ]] || return
    ( login_on ) || echo "Lumen is fine without it. To try again: bash install-lumen.sh --login"
}

omarchy_undo() {
    [ -d "$keep/before" ] || die "Lumen wasn't installed with this script"
    ask "Remove Lumen and go back to Omarchy's own shell?" || exit 0
    login_off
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
    rm -f -- "$HOME"/.local/bin/{lumen,lumen-do,lumen-cursor,lumen-update,lumen-ask,lumen-forum,lumen-settings,lumen-files,lumen-sys,lumen-tools,lumen-lock,lumen-omarchy,lumen-map} "$HOME/.local/share/applications/lumen-map.desktop"; rm -rf -- "$HOME/.local/share/lumen-files"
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
  Omarchy itself stays: its updates, apps and your own settings. Its login screen too, unless you say so at the end.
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
    offer_login
    cat <<'T'
    Super+Space     apps               Super+Ctrl+A    control centre
    Super+Ctrl+T    themes             Super+Ctrl+W    wallpapers
    Super+K         every shortcut     Super+Escape    power menu
  The other keys are still Omarchy's.
T
    exit 0
}
