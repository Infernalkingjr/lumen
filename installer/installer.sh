#!/bin/bash
# Installs the Lumen desktop on Arch Linux (also on a Mac with Asahi), or puts it in place of Omarchy's shell.
#   bash install-lumen.sh           install, or update
#   bash install-lumen.sh --update  only swap in the new Lumen (what the Update button does)
#   bash install-lumen.sh --undo    go back to what you had before
#   bash install-lumen.sh --login     Omarchy: only Lumen's login screen, or again after changing the wallpaper
#   bash install-lumen.sh --no-login  Omarchy: its own login screen back
# KDE stays installed: pick it at the bottom left of the login screen.
main() {
set -uo pipefail
self=$(readlink -f "$0"); yes=0; undo=0; update=0; login=
for a in "$@"; do case $a in --yes) yes=1 ;; --undo) undo=1 ;; --update) update=1 ;; --login) login=on ;; --no-login) login=off ;; *) echo "Unknown option: $a"; exit 1 ;; esac; done

# started with sudo: go on as the person who typed it, Lumen belongs in their home folder
if [ "$EUID" -eq 0 ]; then
    [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] || { echo "Log in as yourself, not as root, then run: bash install-lumen.sh"; exit 1; }
    exec sudo -H -u "$SUDO_USER" bash "$self" "$@"
fi

alive= work=
log=$HOME/lumen-install.log; keep=$HOME/.local/share/lumen-install; C=$HOME/.config
say() { printf '\n\033[1m%s\033[0m\n' "$*"; echo "== $*" >> "$log"; }
die() { printf '\n\033[1;31mStopped: %s\033[0m\nThe details are in %s. Send that file to whoever gave you this.\n' "$*" "$log"; echo "STOPPED: $*" >> "$log"; exit 1; }
ask() { [ $yes = 1 ] && return 0; local r; read -rp "$1 [Y/n] " r </dev/tty; [[ ! $r =~ ^[Nn] ]]; }
echo "=== $(date) $(uname -mr)" >> "$log"

command -v pacman >/dev/null || die "this isn't Arch Linux, it's $(. /etc/os-release; echo "$PRETTY_NAME"). This installer only works on Arch."
command -v systemctl >/dev/null || die "this system doesn't use systemd"
arch=$(uname -m); case $arch in aarch64|x86_64) ;; *) die "Lumen isn't made for $arch" ;; esac

root() { sudo -v </dev/tty 2>/dev/null || sudo -n true || die "your password is needed for this"
         while sleep 50; do sudo -n true; kill -0 $$ 2>/dev/null || exit; done >/dev/null 2>&1 & alive=$!; trap 'kill $alive 2>/dev/null; [ -z "$work" ] || rm -rf -- "$work"' EXIT; }
# ---- shared by both ways to install
unpack() {
    work=$(mktemp -d) || die "no temporary folder"
    trap '[ -z "$alive" ] || kill $alive 2>/dev/null; rm -rf -- "${work:?}"' EXIT
    n=$(grep -anm1 '^__LUMEN__$' "$self" | cut -d: -f1)
    tail -n +$((n + 1)) "$self" > "$work/payload"
    [ "$(sha256sum < "$work/payload" | cut -d' ' -f1)" = "@SUM@" ] || die "the file is damaged, download it again"
    tar -C "$work" -xJf "$work/payload" || die "couldn't unpack the file"
    L=$work/lumen
}
colours() { /usr/bin/python3 -c 'from materialyoucolor.quantize import ImageQuantizeCelebi' 2>> "$log"; }
colour_maker() {
    theme=dynamic
    pip() { env CC=gcc CXX=g++ LDSHARED="gcc -shared" LDCXXSHARED="g++ -shared" /usr/bin/python3 -m pip install --user --break-system-packages --no-cache-dir 'materialyoucolor==3.1.0' >> "$log" 2>&1; }
    # Python on ARM asks for a compiler only its makers have, so name the normal one
    colours || pip
    colours || { theme=tokyo-night; echo "It didn't build, so Lumen starts with a fixed theme. The rest works."; }
}
copy_lumen() {
    mkdir -p "$HOME/.local/bin" "$C"/{hypr,foot,quickshell,lumen/themes} "$HOME/Pictures/Wallpapers"
    # an update: Lumen shows what's new once it's back
    mkdir -p "$HOME/.cache/lumen"
    # the first time: the tour
    if [ -d "$C/quickshell/lumen" ]; then touch "$HOME/.cache/lumen/whats-new"; else touch "$HOME/.cache/lumen/welcome"; fi
    install -m 755 "$L"/bin/* "$HOME/.local/bin/" || die "couldn't copy Lumen"
    rm -rf -- "${C:?}/quickshell/lumen"
    cp -r "$L/quickshell/lumen" "$C/quickshell/lumen" && cp "$L"/themes/*.json "$C/lumen/themes/" || die "couldn't copy Lumen"
    # Lumen Files, with its own place in the launcher
    F=$HOME/.local/share/lumen-files; rm -rf -- "${F:?}"; mkdir -p "$HOME/.local/share/applications"
    cp -r "$L/files" "$F" && ln -sfn "$F/lumen-map" "$HOME/.local/bin/lumen-map" || die "couldn't copy Lumen Files"
    printf '%s\n' "[Desktop Entry]" Type=Application "Name=Lumen Files" "Comment=Your folders, and a map of all of them" "Exec=env \"PATH=$HOME/.local/bin:/usr/local/bin:/usr/bin\" \"$HOME/.local/bin/lumen-map\" %f" \
        Icon=folder "Categories=Utility;" "Keywords=files;folders;manager;map;" StartupWMClass=lumen-map > "$HOME/.local/share/applications/lumen-map.desktop"
    # Pigeon and hum aren't installed by this, only kept ready for `lumen-more install`
    B=$HOME/.local/share/lumen-more; rm -rf -- "${B:?}"; cp -r "$L/more" "$B" || die "couldn't copy Pigeon and hum"
    cp -n "$L"/wallpapers/* "$HOME/Pictures/Wallpapers/" 2>/dev/null
}
offer_more() {   # once, and never without someone there to answer
    [ $yes = 1 ] || [ -e "$keep/more-asked" ] && return
    touch "$keep/more-asked"; local r a
    printf '\n  Lumen comes with:\n    Pigeon   Gmail, your calendar, to-do and news\n'
    [ -d "$HOME/.local/share/lumen-more/hum" ] && printf '    hum      a music player with lyrics, playlists and mixes\n'
    echo
    for a in pigeon hum; do
        [ -e "$HOME/.local/share/$a" ] || [ ! -d "$HOME/.local/share/lumen-more/$a" ] && continue
        read -rp "Install $a? [y/N] " r </dev/tty
        [[ $r =~ ^[Yy] ]] || continue
        "$HOME/.local/bin/lumen-more" install $a </dev/tty || echo "Lumen is fine without it. You can try again later."
    done
    echo "You can still get it in Studio, under Apps."
}
drop_more() {   # before Lumen's own files go
    local a; for a in pigeon hum; do [ -f "$HOME/.local/share/$a/lumen-version" ] && "$HOME/.local/bin/lumen-more" remove $a </dev/tty; done
    rm -rf -- "$HOME/.local/share/lumen-more" "$HOME/.local/bin/lumen-more"
    # what the extras changed in other programs goes back to how it was
    [ -f "$C/quickshell/lumen/extras/dye.py" ] && python3 -I "$C/quickshell/lumen/extras/dye.py" off all >/dev/null 2>&1
    return 0
}
first_look() {
    [ -f "$C/lumen/state.json" ] || jq -n --arg t $theme --arg w "$HOME/Pictures/Wallpapers/aurora.live.png" '{theme: $t, wallpaper: $w, cursor: "lumen"}' > "$C/lumen/state.json"
    env -u HYPRLAND_INSTANCE_SIGNATURE "$HOME/.local/bin/lumen" init >> "$log" 2>&1 || die "Lumen couldn't set its colours"
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >> "$log" 2>&1
}
check_hypr() {   # check_hypr [FILE]
    run=${XDG_RUNTIME_DIR:-$work/run}; mkdir -p -m 700 "$run"
    XDG_RUNTIME_DIR=$run Hyprland --verify-config --config "${1:-$C/hypr/hyprland.lua}" > "$work/check" 2>&1; local bad=$?
    cat "$work/check" >> "$log"; return $bad
}

# ---- a new version over the old one: Lumen's own files only. Hyprland's settings, the login screen and yours stay.
# Leaves with 3 if a program is missing, because then the whole installer has to run
update_only() {
    [ -d "$keep/before" ] && [ -d "$C/quickshell/lumen" ] || exit 3
    [ -e "$C/hypr/lumen_rice.lua" ] && die "Lumen is here through Rice Bowl. Nothing was changed"
    [ -z "$(pacman -T "${common[@]}")" ] || exit 3
    unpack
    ours=(.config/quickshell/lumen .config/hypr/lumen_omarchy.lua .local/bin/lumen .local/bin/lumen-do .local/bin/lumen-cursor .local/bin/lumen-update .local/bin/lumen-omarchy .local/bin/lumen-more .local/bin/lumen-ask .local/bin/lumen-forum .local/bin/lumen-settings .local/bin/lumen-files .local/bin/lumen-sys .local/bin/lumen-tools .local/bin/lumen-lock .local/share/lumen-more .local/share/lumen-files .local/bin/lumen-map .local/share/applications/lumen-map.desktop)
    old=$keep/previous; rm -rf -- "${old:?}"; mkdir -p "$old"
    for f in "${ours[@]}"; do [ -e "$HOME/$f" ] && { mkdir -p "$old/$(dirname "$f")"; cp -a "$HOME/$f" "$old/$f" || die "couldn't keep a copy of the old version"; }; done
    onto=0; [ -e "$C/hypr/lumen_omarchy.lua" ] && onto=1
    running() { quickshell list -a -j 2>/dev/null | jq -e --arg p "$C/quickshell/lumen/" 'any(.[]; .config_path | startswith($p))' >/dev/null 2>&1; }
    begin() {
        [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || return 0   # not logged in to it now
        if [ $onto = 1 ]; then "$HOME/.local/bin/lumen-omarchy" start; else "$HOME/.local/bin/lumen" lock refresh; (cd "$HOME" && "$HOME/.local/bin/lumen" start); for _ in {1..20}; do running && break; sleep 0.3; done; sleep 2; running; fi
    } >> "$log" 2>&1
    end_lumen() { for _ in 1 2 3; do timeout 30 quickshell kill -c lumen --any-display >> "$log" 2>&1 || break; done; }
    end_lumen
    (   copy_lumen
        if [ $onto = 1 ]; then
            sed -i '1s|.*|#!/usr/bin/python3|' "$HOME"/.local/bin/{lumen,lumen-cursor}
            install -m 755 "$L/omarchy/lumen-omarchy" "$HOME/.local/bin/" && cp "$L/omarchy/lumen_omarchy.lua" "$C/hypr/" || die "couldn't copy Lumen"
        fi ) && begin && exit 0
    end_lumen; rm -f -- "$HOME/.cache/lumen/whats-new"
    for f in "${ours[@]}"; do rm -rf -- "${HOME:?}/$f"; [ -e "$old/$f" ] && cp -a "$old/$f" "$HOME/$f"; done
    begin
    die "the new version didn't start, so the old one is back"
}
# what Lumen itself uses, on both
common=(hyprland quickshell hypridle hyprlock hyprsunset hyprpicker qt6-svg qt6-multimedia qt6-multimedia-ffmpeg qt6-imageformats
    foot btop grim slurp wl-clipboard wtype jq zbar tesseract tesseract-data-eng gpu-screen-recorder brightnessctl playerctl upower libnotify file
    ffmpeg imagemagick librsvg python python-pillow wireplumber libpulse flatpak xdg-utils
    inter-font ttf-jetbrains-mono-nerd ttf-material-symbols-variable adw-gtk-theme papirus-icon-theme)
# Lumen Files works without these, only not for PDF pictures and searching inside files
nice=(poppler ripgrep)
[ $update = 1 ] && update_only

@OMARCHY@
if [ -d "$om/default/hypr" ] || [ -d "$HOME/.local/share/omarchy/default" ]; then
    if [ -n "$login" ]; then login_only; elif [ $undo = 1 ]; then omarchy_undo; else omarchy_install; fi
fi

[ -z "$login" ] || die "that's for Omarchy. Here the login screen comes with the rest: bash install-lumen.sh"

mine=(hypr foot quickshell/lumen lumen gtk-3.0/settings.ini gtk-3.0/gtk.css gtk-4.0/gtk.css)
conf=/etc/sddm.conf.d/zzz-lumen.conf

if [ $undo = 1 ]; then
    [ -d "$keep/before" ] || die "Lumen wasn't installed with this script"
    ask "Remove Lumen and put your old login screen and settings back?" || exit 0
    root
    old=$(cat "$keep/login" 2>/dev/null)
    sudo rm -f $conf /etc/systemd/logind.conf.d/lumen.conf
    [ -f /etc/sddm.conf.before-lumen ] && sudo mv /etc/sddm.conf.before-lumen /etc/sddm.conf
    if [ -n "$old" ] && [ "$old" != sddm.service ]; then
        sudo systemctl disable sddm.service >> "$log" 2>&1
        sudo systemctl enable --force "$old" >> "$log" 2>&1 || die "couldn't switch the login screen back to $old"
    fi
    for f in "${mine[@]}"; do
        # moved, not deleted: there can be things of yours in it
        [ -e "$C/$f" ] && mkdir -p "$(dirname "$keep/after/$f")" && mv "$C/$f" "$keep/after/$f"
        [ -e "$keep/before/$f" ] && mkdir -p "$(dirname "$C/$f")" && cp -a "$keep/before/$f" "$C/$f"
    done
    drop_more
    rm -f -- "$HOME"/.local/bin/{lumen,lumen-do,lumen-cursor,lumen-update,lumen-ask,lumen-forum,lumen-settings,lumen-files,lumen-sys,lumen-tools,lumen-lock,lumen-map} "$HOME/.local/share/applications/lumen-map.desktop"; rm -rf -- "$HOME/.local/share/lumen-files"
    icon=$HOME/.local/share/icons/default/index.theme
    grep -qs 'written by `lumen' "$icon" && rm -f -- "$icon"
    mv "$keep" "$keep-undone-$(date +%s)"
    say "Done. Restart to finish. The programs it installed are still there, they do no harm."
    exit 0
fi

cat <<'T'

  Lumen

  This installs a new desktop next to the one you have. It will:
    - update your system and install what Lumen needs
    - set up Lumen, and a matching login screen
  KDE and your files stay. It takes a while: plug in the charger.
  To take it off again:  bash install-lumen.sh --undo

T
ask "Start?" || exit 0
[ "$(df --output=avail -k / | tail -1)" -gt 6000000 ] || die "there's less than 6 GB of free space"
curl -sSf -m 20 -o /dev/null https://archlinux.org || die "no internet"
echo "Type your login password if it asks. You won't see it while you type."
root
unpack

say "1/5  Updating the system and installing programs"
pkgs=(hyprland quickshell hypridle hyprlock hyprsunset hyprpicker hyprpolkitagent xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xorg-xwayland
    sddm qt6-declarative qt6-svg qt6-wayland qt6-multimedia qt6-multimedia-ffmpeg qt6-imageformats qt6-shadertools
    foot nautilus gnome-calculator btop grim slurp wl-clipboard wtype jq zbar tesseract tesseract-data-eng gpu-screen-recorder
    brightnessctl playerctl upower libnotify file ffmpeg imagemagick librsvg python python-pillow python-pip gcc
    pipewire pipewire-pulse wireplumber libpulse networkmanager bluez bluez-utils flatpak xdg-utils gtk3 gsettings-desktop-schemas
    inter-font ttf-jetbrains-mono-nerd ttf-material-symbols-variable noto-fonts noto-fonts-emoji adw-gtk-theme papirus-icon-theme "${nice[@]}")
keys=(); for k in archlinux-keyring archlinuxarm-keyring asahi-alarm-keyring; do pacman -Q $k >/dev/null 2>&1 && keys+=($k); done
get() { sudo pacman "$@" --noconfirm --needed 2>&1 | tee -a "$log"; return "${PIPESTATUS[0]}"; }
ok=0
for try in 1 2 3; do   # mirrors drop out now and then
    { [ ${#keys[@]} = 0 ] || get -Sy "${keys[@]}"; } && get -Syu "${pkgs[@]}" && ok=1 && break
    echo "That didn't work, trying again ($try of 3)"; sleep 5
done
[ $ok = 1 ] || die "the programs didn't install. Nothing else was changed"

say "2/5  Building the colour maker"
colour_maker

say "3/5  Setting up Lumen"
if [ ! -d "$keep/before" ]; then   # what was there before Lumen, kept once
    mkdir -p "$keep/before.new"
    for f in "${mine[@]}"; do [ -e "$C/$f" ] && mkdir -p "$(dirname "$keep/before.new/$f")" && { cp -a "$C/$f" "$keep/before.new/$f" || die "couldn't back up $f"; }; done
    basename "$(readlink -f /etc/systemd/system/display-manager.service)" 2>/dev/null | grep '\.service$' > "$keep/login"
    mv "$keep/before.new" "$keep/before"
fi
copy_lumen
cp "$L"/config/hypr/* "$C/hypr/" && cp "$L/config/foot/foot.ini" "$C/foot/" || die "couldn't copy Lumen"

# the keyboard layout KDE uses, or else the system's
layout= variant=
if command -v kreadconfig6 >/dev/null; then
    layout=$(kreadconfig6 --file kxkbrc --group Layout --key LayoutList); variant=$(kreadconfig6 --file kxkbrc --group Layout --key VariantList)
fi
if [ -z "$layout" ]; then
    layout=$(localectl status 2>/dev/null | awk '/X11 Layout/ {print $3}'); variant=$(localectl status 2>/dev/null | awk '/X11 Variant/ {print $3}')
fi
[[ $layout =~ ^[a-z,]+$ ]] || { layout=us; variant=; }
[[ $variant =~ ^[a-zA-Z0-9_,-]*$ ]] || variant=
sed -i "s/@LAYOUT@/$layout/; s/@VARIANT@/$variant/" "$C/hypr/hyprland.lua"

first_look
check_hypr || die "Hyprland doesn't like its settings. Your login screen wasn't changed, so KDE works as before"

say "4/5  Setting up the login screen"
mkdir -p "$work/sddm/theme"; cp "$L"/sddm/* "$work/sddm/theme/"; mv "$work/sddm/theme/update-look.sh" "$work/sddm/"
bash "$work/sddm/update-look.sh" >> "$log" 2>&1 || die "couldn't make the login screen. Yours wasn't changed"
new=/usr/share/sddm/themes/lumen
sudo rm -rf $new && sudo install -d -m 755 $new && sudo install -m 644 "$work"/sddm/theme/* $new/ || die "couldn't copy the login screen"

sudo mkdir -p /etc/sddm.conf.d /etc/systemd/logind.conf.d
# /etc/sddm.conf is read last, so a theme named there would win
if grep -qsE '^[[:space:]]*(Current|InputMethod)[[:space:]]*=' /etc/sddm.conf; then
    [ -f /etc/sddm.conf.before-lumen ] || sudo cp -a /etc/sddm.conf /etc/sddm.conf.before-lumen
    sudo sed -i -E 's/^[[:space:]]*(Current|InputMethod)[[:space:]]*=/#&/' /etc/sddm.conf
fi
others=(); for f in /etc/sddm.conf /etc/sddm.conf.d/*; do [ -f "$f" ] && [ "$f" != $conf ] && others+=("$f"); done
has() { [ ${#others[@]} -gt 0 ] && grep -qhE "^[[:space:]]*$1[[:space:]]*=[[:space:]]*[^[:space:]]" "${others[@]}"; }
was=$(cat "$keep/login" 2>/dev/null)
{
    echo "# Lumen's login screen. To go back: bash install-lumen.sh --undo"
    printf '[Theme]\nCurrent=lumen\n\n[General]\nInputMethod=\n'
    # a login screen that already works keeps the way it draws. A new one draws with what Plasma uses
    if [ "$was" != sddm.service ] && ! has DisplayServer; then
        echo DisplayServer=wayland
        if command -v kwin_wayland >/dev/null && pacman -Q layer-shell-qt >/dev/null 2>&1; then
            printf 'GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell\n\n[Wayland]\nCompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1\n'
        else
            printf '\n[Wayland]\nCompositorCommand=start-hyprland -- --config /usr/share/sddm/themes/lumen/hyprland.lua\n'
            echo 'hl.config({ misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 }, animations = { enabled = false } })' | sudo tee $new/hyprland.lua >/dev/null
        fi
    fi
    has User && printf '\n[Autologin]\nSession=hyprland\n'
} > "$work/conf"
sudo install -m 644 "$work/conf" $conf || die "couldn't write the login settings"
# Lumen is picked already at the first login
printf '[Last]\nSession=/usr/share/wayland-sessions/hyprland.desktop\nUser=%s\n' "$(id -un)" > "$work/state"
sudo install -d -o sddm -g sddm /var/lib/sddm && sudo install -m 600 -o sddm -g sddm "$work/state" /var/lib/sddm/state.conf
# the power button opens Lumen's menu instead of switching off
printf '[Login]\nHandlePowerKey=ignore\n' | sudo tee /etc/systemd/logind.conf.d/lumen.conf >/dev/null

for f in Main.qml theme.conf background.jpg; do [ -s "$new/$f" ] || die "the login screen isn't complete"; done
if [ "$was" != sddm.service ]; then
    [ -z "$was" ] || sudo systemctl disable "$was" >> "$log" 2>&1
    if ! sudo systemctl enable --force sddm.service >> "$log" 2>&1; then
        [ -z "$was" ] || sudo systemctl enable --force "$was" >> "$log" 2>&1
        die "couldn't switch the login screen, so you have the old one"
    fi
    sudo systemctl set-default graphical.target >> "$log" 2>&1
fi

offer_more
say "5/5  Done"
cat <<'T'
  Restart, then log in. Lumen is already picked; KDE is at the bottom left.
  On a Mac, Super is the Command key:
    Super+Space   apps            Super+Return  terminal
    Super+W       close window    Super+K       every shortcut
  If the login screen stays black: Ctrl+Alt+F3 (with fn on a Mac), log in there, and run
    bash install-lumen.sh --undo
T
[ $yes = 1 ] || { ask "Restart now?" && systemctl reboot; }
exit 0
}
main "$@"; exit
__LUMEN__
