-- The Hyprland that Lumen's login screen runs in: one full-screen layer, and it ends with it. See greeter.
-- the picture sizes itself after the screen
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({
    input = { kb_layout = os.getenv("LUMEN_LOGIN_LAYOUTS") or "us", kb_variant = os.getenv("LUMEN_LOGIN_VARIANTS") or "", kb_options = "", touchpad = { tap_to_click = true } },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0, background_color = "rgb(000000)", disable_watchdog_warning = true },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    animations = { enabled = false },
    cursor = { hide_on_key_press = true },
    xwayland = { enabled = false },
})
-- the boot picture gives way to this one, where Hyprland can do that
if hl.get_config("misc.startup_hold_layer") ~= nil then hl.config({ misc = { startup_hold_layer = "overlay:lumen-login" } }) end
hl.on("hyprland.start", function()
    hl.exec_cmd([[sh -c 'echo $$ > "$LUMEN_LOGIN_RUN/pid"; exec systemd-cat --identifier=lumen-login quickshell --log-rules quickshell.io.socket=false --path /usr/local/lib/lumen-login/shell.qml'; hyprctl dispatch 'hl.dsp.exit()']])
end)
