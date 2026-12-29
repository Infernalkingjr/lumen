-- Lumen on Omarchy: Omarchy's shell is stopped while Lumen runs, so the keys that
-- talked to it go to Lumen. Everything else stays Omarchy's.
-- Loaded by one line in hyprland.lua. To remove it: bash install-lumen.sh --undo
local QS = "qs -c lumen ipc call lumen "
local LUMEN = "~/.local/bin/lumen"
local DO = "~/.local/bin/lumen-do "

-- Launcher, menus, Studio
o.rebind("SUPER + SPACE",                "Launcher", QS .. "launcher")
o.rebind("SUPER + CTRL + V",             "Clipboard history", QS .. "clipboard")
o.rebind("SUPER + CTRL + E",             "Emoji", QS .. "emoji")
o.rebind("SUPER + E",                      "Overview of every workspace", QS .. "overview")
o.rebind("SUPER + M",                      "Hide this window", QS .. "hide")
o.rebind("SUPER + ALT + M",                "Bring back a hidden window", QS .. "unhide")
o.rebind("SUPER + ALT + SPACE",          "App store", QS .. "studio apps")
o.rebind("SUPER + ESCAPE",               "Power menu", QS .. "power")
o.rebind("XF86PowerOff",                 "Power menu", QS .. "power", { locked = true })
o.rebind("SUPER + K",                    "Keybindings", QS .. "studio keys")
o.rebind("SUPER + SHIFT + SPACE",        "Hide / show the island", QS .. "island")
o.rebind("SUPER + CTRL + SPACE",         "Wallpapers", QS .. "studio walls")
o.rebind("SUPER + SHIFT + CTRL + SPACE", "Themes", QS .. "studio themes")
o.rebind("SUPER + CTRL + T",             "Themes", QS .. "studio themes")
o.rebind("SUPER + CTRL + ALT + W",       "Random wallpaper", LUMEN .. " wall random")
o.rebind("SUPER + D",                    "Discover wallpapers", QS .. "studio discover")
o.rebind("SUPER + CTRL + A",             "Control centre", QS .. "control")
o.rebind("SUPER + CTRL + B",             "Control centre", QS .. "control")
o.rebind("SUPER + CTRL + N",             "Control centre", QS .. "control")
o.rebind("SUPER + CTRL + O",             "Control centre", QS .. "control")
o.rebind("SUPER + CTRL + I",             "Toggle stay awake", QS .. "caffeine")
o.rebind("SUPER + CTRL + L",             "Lock", "~/.local/bin/lumen-lock || pidof hyprlock || hyprlock")
o.rebind("SUPER + CTRL + ALT + T",       "Show time", DO .. "time")
o.rebind("SUPER + CTRL + ALT + B",       "Show battery", DO .. "battery")

-- Lists in the launcher, for menus Omarchy's shell used to show
o.rebind("SUPER + CTRL + W",             "Wallpapers", QS .. "studio walls")
o.rebind("SUPER + CTRL + C",             "Capture menu", QS .. "menu capture")
o.rebind("ALT + PRINT",                  "Start / stop screen recording", QS .. "menu record")
o.rebind("SUPER + Z",                    "Scenes", QS .. "scenes")
o.rebind("SUPER + Y",                    "Forum and chat", QS .. "forum")
o.rebind("SUPER + period",                    "Ask", QS .. "ask")
o.rebind("SUPER + CTRL + S",             "Share files", "omarchy-menu-share file")
o.rebind("SUPER + CTRL + R",             "Set reminder", QS .. "menu reminder")
o.rebind("SUPER + N",                    "Add a task", QS .. "menu task")

-- Notifications
o.rebind("SUPER + comma",               "Open newest notification", QS .. "notifAct")
o.rebind("SUPER + ALT + comma",         "Dismiss newest notification", QS .. "notifDismiss")
o.rebind("SUPER + SHIFT + comma",       "Dismiss all notifications", QS .. "notifClear")
o.rebind("SUPER + CTRL + comma",        "Notification history", QS .. "control")
o.rebind("SUPER + SHIFT + ALT + comma", "Notification history", QS .. "control")
o.rebind("SUPER + CTRL + ALT + comma",  "Do not disturb", QS .. "dnd")

-- Volume, brightness and media (Lumen shows its own OSD)
local vol = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ "
local bri = "brightnessctl -q set "
local osd = " && " .. QS .. "brightness"
o.rebind("XF86AudioRaiseVolume",          "Volume up",   vol .. "5%+", { locked = true, repeating = true })
o.rebind("XF86AudioLowerVolume",          "Volume down", vol .. "5%-", { locked = true, repeating = true })
o.rebind("XF86AudioMute",                 "Mute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", { locked = true })
o.rebind("XF86MonBrightnessUp",           "Brightness up",   bri .. "5%+" .. osd, { locked = true, repeating = true })
o.rebind("XF86MonBrightnessDown",         "Brightness down", bri .. "5%-" .. osd, { locked = true, repeating = true })
o.rebind("SHIFT + XF86MonBrightnessUp",   "Brightness max", bri .. "100%" .. osd, { locked = true })
o.rebind("SHIFT + XF86MonBrightnessDown", "Brightness min", bri .. "1%" .. osd, { locked = true })
o.rebind("XF86AudioNext",                 "Next track",     "playerctl next",       { locked = true })
o.rebind("ALT + XF86AudioPlay",           "Next track",     "playerctl next",       { locked = true })
o.rebind("XF86AudioPause",                "Play / pause",   "playerctl play-pause", { locked = true })
o.rebind("XF86AudioPlay",                 "Play / pause",   "playerctl play-pause", { locked = true })
o.rebind("XF86AudioPrev",                 "Previous track", "playerctl previous",   { locked = true })
o.rebind("ALT + SHIFT + XF86AudioPlay",   "Previous track", "playerctl previous",   { locked = true })

-- The island blurs what's behind it; its wallpaper layer doesn't animate in.
hl.layer_rule({ match = { namespace = "^lumen-island$" }, blur = true, ignore_alpha = 0.5, no_anim = true })
hl.layer_rule({ match = { namespace = "^lumen-wallpaper$" }, no_anim = true })

-- Lumen's window border colours (written by `lumen theme set`).
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/lumen.lua")

hl.on("hyprland.start", function()
  hl.exec_cmd("sh -c 'sleep 3; exec \"$HOME/.local/bin/lumen-omarchy\" start'")
end)
