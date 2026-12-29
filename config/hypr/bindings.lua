-- Lumen's keybindings. SUPER is the Command key on a Mac.
-- Every bind() is also listed in Lumen's Studio → Keys tab (and with Super+K).

local HOME  = os.getenv("HOME")
local LUMEN = HOME .. "/.local/bin/lumen"
local DO    = HOME .. "/.local/bin/lumen-do "
local QS    = "qs -c lumen ipc call lumen "

local terminal = "foot"
local browser  = DO .. "browser"

-- ---------- helper: bind + remember for the Keys tab ----------
local list, section = {}, "General"
local function group(name) section = name end
local function bind(keys, desc, action, opts)
    local dsp = action
    if type(action) == "string" then dsp = hl.dsp.exec_cmd(action) end
    if opts then hl.bind(keys, dsp, opts) else hl.bind(keys, dsp) end
    if desc then list[#list + 1] = { section, keys, desc } end
end
local function cmd_exists(c) return os.execute("command -v " .. c .. " >/dev/null 2>&1") == true end

local function send_shortcut_once(mods, key)
    return function()
        hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
        hl.timer(function()
            hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
        end, { timeout = 50, type = "oneshot" })
    end
end
local function is_terminal()
    local w = hl.get_active_window()
    local c = w and w.class or ""
    return c == "foot" or c:find("dnkl.foot", 1, true) ~= nil or c == "lumen.qconsole" or c == "kitty"
end
local function clip(mods, key, tmods, tkey)
    return function()
        if is_terminal() then send_shortcut_once(tmods, tkey)() else send_shortcut_once(mods, key)() end
    end
end

---------------------------------------------------------------- APPS
group("Apps")
bind("SUPER + RETURN",               "Terminal", terminal)
bind("SUPER + SHIFT + RETURN",       "Browser", browser)
bind("SUPER + SHIFT + B",            "Browser", browser)
bind("SUPER + SHIFT + F",            "File manager", "nautilus --new-window")
bind("SUPER + ALT + SHIFT + F",      "File manager", "nautilus --new-window")
bind("SUPER + SHIFT + Q",            "Calculator", "gnome-calculator")
bind("XF86Calculator",               "Calculator", "gnome-calculator")
bind("SUPER + SHIFT + T",            "Activity (btop)", terminal .. " -e btop")
bind("SUPER + SHIFT + A",            "ChatGPT", DO .. "webapp https://chatgpt.com")
bind("SUPER + SHIFT + Y",            "YouTube", DO .. "webapp https://youtube.com/")

---------------------------------------------------------------- LUMEN
group("Lumen")
bind("SUPER + SPACE",                "Launcher", QS .. "launcher")
bind("SUPER + ALT + SPACE",          "App store", QS .. "studio apps")
bind("SUPER + SHIFT + code:201",     "Launcher", QS .. "launcher")
bind("SUPER + ESCAPE",               "Power menu", QS .. "power")
bind("XF86PowerOff",                 "Power menu", QS .. "power", { locked = true })
bind("SUPER + K",                    "Keybindings", QS .. "studio keys")
bind("SUPER + SHIFT + SPACE",        "Hide / show the island", QS .. "island")
bind("SUPER + CTRL + SPACE",         "Wallpapers", QS .. "studio walls")
bind("SUPER + CTRL + W",             "Wallpapers", QS .. "studio walls")
bind("SUPER + CTRL + ALT + W",       "Random wallpaper", LUMEN .. " wall random")
bind("SUPER + SHIFT + CTRL + SPACE", "Themes", QS .. "studio themes")
bind("SUPER + CTRL + T",             "Themes", QS .. "studio themes")
bind("SUPER + D",                    "Discover wallpapers", QS .. "studio discover")
bind("SUPER + CTRL + A",             "Control centre (audio)", QS .. "control")
bind("SUPER + CTRL + B",             "Control centre (Bluetooth)", QS .. "control")
bind("SUPER + CTRL + N",             "Control centre (network)", QS .. "control")
bind("SUPER + CTRL + P",             "Control centre (power)", QS .. "control")
bind("SUPER + CTRL + ALT + D",       "Control centre (calendar)", QS .. "control")
bind("SUPER + CTRL + O",             "Control centre (toggles)", QS .. "control")
bind("SUPER + CTRL + H",             "Control centre (hardware)", QS .. "control")
bind("SUPER + CTRL + I",             "Toggle stay awake (no idle lock)", QS .. "caffeine")
bind("SUPER + CTRL + L",             "Lock", "~/.local/bin/lumen-lock || pidof hyprlock || hyprlock")
bind("SUPER + CTRL + V",             "Clipboard history", QS .. "clipboard")
bind("SUPER + CTRL + E",             "Emoji", QS .. "emoji")
bind("SUPER + E",                    "Overview of every workspace", QS .. "overview")
bind("SUPER + CTRL + ALT + T",       "Show time", DO .. "time")
bind("SUPER + CTRL + ALT + B",       "Show battery", DO .. "battery")
bind("SUPER + SLASH",                "Display scale up", DO .. "scale up")
bind("SUPER + ALT + SLASH",          "Display scale down", DO .. "scale down")

---------------------------------------------------------------- NOTIFICATIONS
group("Notifications")
bind("SUPER + comma",                "Open newest notification's action", QS .. "notifAct")
bind("SUPER + ALT + comma",          "Dismiss newest notification", QS .. "notifDismiss")
bind("SUPER + SHIFT + comma",        "Dismiss all notifications", QS .. "notifClear")
bind("SUPER + SHIFT + ALT + comma",  "Notification history", QS .. "control")
bind("SUPER + CTRL + comma",         "Notification history", QS .. "control")
bind("SUPER + CTRL + ALT + comma",   "Do not disturb", QS .. "dnd")

---------------------------------------------------------------- CLIPBOARD & INPUT
group("Clipboard & input")
bind("SUPER + A", "Select all", send_shortcut_once("CTRL", "A"))
bind("SUPER + C", "Copy (works in terminals too)", clip("CTRL", "C", "CTRL SHIFT", "C"))
bind("SUPER + V", "Paste (works in terminals too)", clip("CTRL", "V", "CTRL SHIFT", "V"))
bind("SUPER + X", "Cut", send_shortcut_once("CTRL", "X"))

---------------------------------------------------------------- CAPTURE
group("Capture")
bind("PRINT",                  "Screenshot (pick an area)", DO .. "screenshot area")
bind("SHIFT + PRINT",          "Screenshot (whole screen)", DO .. "screenshot screen")
bind("SUPER + CTRL + ALT + C", "Screenshot (pick an area)", DO .. "screenshot area")
bind("SUPER + CTRL + C",       "Capture menu", QS .. "menu capture")
bind("ALT + PRINT",            "Start / stop screen recording", QS .. "menu record")
bind("SUPER + Z",              "Scenes", QS .. "scenes")
bind("SUPER + Y",              "Forum and chat", QS .. "forum")
bind("SUPER + period",              "Ask", QS .. "ask")
bind("SUPER + CTRL + R",       "Reminders", QS .. "menu reminder")
bind("SUPER + N",              "Add a task", QS .. "menu task")
bind("SUPER + CTRL + ALT + R", "Reminders", QS .. "menu reminder")
bind("SUPER + PRINT",          "Colour picker", DO .. "color")
bind("SUPER + CTRL + PRINT",   "Copy text from the screen (OCR)", DO .. "ocr")

---------------------------------------------------------------- WINDOWS
group("Windows")
bind("SUPER + W",           "Close window", hl.dsp.window.close())
bind("SUPER + Q",           "Close window", hl.dsp.window.close())
bind("CTRL + ALT + DELETE", "Close all windows", DO .. "close-all")
bind("SUPER + J",           "Toggle split", hl.dsp.layout("togglesplit"))
bind("SUPER + P",           "Pseudo-tile", hl.dsp.window.pseudo())
bind("SUPER + T",           "Float / tile", hl.dsp.window.float({ action = "toggle" }))
bind("SUPER + F",           "Full screen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + ALT + F",     "Full width", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind("SUPER + O",           "Pop out (float + pin)", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    hl.dispatch(hl.dsp.window.pin())
end)
bind("SUPER + M",           "Hide this window", QS .. "hide")
bind("SUPER + ALT + M",     "Bring back a hidden window", QS .. "unhide")
bind("SUPER + L",           "Cycle layout (dwindle / master / scrolling)", function()
    local order = { dwindle = "master", master = "scrolling", scrolling = "dwindle" }
    local cur = hl.get_config("general.layout") or "dwindle"
    hl.config({ general = { layout = order[cur] or "dwindle" } })
end)
bind("SUPER + ALT + L",     "Cycle layout back", function()
    local order = { dwindle = "scrolling", scrolling = "master", master = "dwindle" }
    local cur = hl.get_config("general.layout") or "dwindle"
    hl.config({ general = { layout = order[cur] or "dwindle" } })
end)
local gaps_on = true
bind("SUPER + SHIFT + BACKSPACE", "Toggle gaps", function()
    gaps_on = not gaps_on
    hl.config({ general = { gaps_in = gaps_on and 6 or 0, gaps_out = gaps_on and 12 or 0 } })
end)

bind("SUPER + LEFT",  "Focus left",  hl.dsp.focus({ direction = "l" }))
bind("SUPER + RIGHT", "Focus right", hl.dsp.focus({ direction = "r" }))
bind("SUPER + UP",    "Focus up",    hl.dsp.focus({ direction = "u" }))
bind("SUPER + DOWN",  "Focus down",  hl.dsp.focus({ direction = "d" }))
bind("SUPER + SHIFT + LEFT",  "Swap left",  hl.dsp.window.swap({ direction = "l" }))
bind("SUPER + SHIFT + RIGHT", "Swap right", hl.dsp.window.swap({ direction = "r" }))
bind("SUPER + SHIFT + UP",    "Swap up",    hl.dsp.window.swap({ direction = "u" }))
bind("SUPER + SHIFT + DOWN",  "Swap down",  hl.dsp.window.swap({ direction = "d" }))

bind("ALT + TAB",           "Next window", hl.dsp.window.cycle_next())
bind("ALT + TAB",           nil, hl.dsp.window.bring_to_top())
bind("ALT + SHIFT + TAB",   "Previous window", hl.dsp.window.cycle_next({ next = false }))
bind("ALT + SHIFT + TAB",   nil, hl.dsp.window.alter_zorder({ mode = "bottom" }))
bind("CTRL + ALT + TAB",         "Next monitor", hl.dsp.focus({ monitor = "+1" }))
bind("CTRL + ALT + SHIFT + TAB", "Previous monitor", hl.dsp.focus({ monitor = "-1" }))

-- resize: Super + minus / equals (code:20 / code:21), Shift for height, Alt = a little, Ctrl = a lot
for _, m in ipairs({ { "", 100, "" }, { "ALT + ", 25, " a little" }, { "CTRL + ", 300, " a lot" } }) do
    local mod, n, how = m[1], m[2], m[3]
    bind("SUPER + " .. mod .. "code:20", "Wider" .. how,    hl.dsp.window.resize({ x = -n, y = 0, relative = true }))
    bind("SUPER + " .. mod .. "code:21", "Narrower" .. how, hl.dsp.window.resize({ x = n, y = 0, relative = true }))
    bind("SUPER + SHIFT + " .. mod .. "code:20", "Shorter" .. how, hl.dsp.window.resize({ x = 0, y = -n, relative = true }))
    bind("SUPER + SHIFT + " .. mod .. "code:21", "Taller" .. how,  hl.dsp.window.resize({ x = 0, y = n, relative = true }))
end
bind("SUPER + mouse:272", "Move window (drag)",   hl.dsp.window.drag(),   { mouse = true })
bind("SUPER + mouse:273", "Resize window (drag)", hl.dsp.window.resize(), { mouse = true })

bind("SUPER + CTRL + Z", "Zoom in", function()
    hl.config({ cursor = { zoom_factor = (hl.get_config("cursor.zoom_factor") or 1) + 1 } })
end)
bind("SUPER + CTRL + ALT + Z", "Reset zoom", function() hl.config({ cursor = { zoom_factor = 1 } }) end)

---------------------------------------------------------------- GROUPS (tabs)
group("Window groups")
bind("SUPER + G",                "Group / ungroup", hl.dsp.group.toggle())
bind("SUPER + ALT + G",          "Take window out of group", hl.dsp.window.move({ out_of_group = true }))
bind("SUPER + ALT + LEFT",       "Into group on the left",  hl.dsp.window.move({ into_group = "l" }))
bind("SUPER + ALT + RIGHT",      "Into group on the right", hl.dsp.window.move({ into_group = "r" }))
bind("SUPER + ALT + UP",         "Into group above",        hl.dsp.window.move({ into_group = "u" }))
bind("SUPER + ALT + DOWN",       "Into group below",        hl.dsp.window.move({ into_group = "d" }))
bind("SUPER + ALT + TAB",        "Next tab in group",       hl.dsp.group.next())
bind("SUPER + ALT + SHIFT + TAB","Previous tab in group",   hl.dsp.group.prev())
bind("SUPER + CTRL + LEFT",      "Previous tab in group",   hl.dsp.group.prev())
bind("SUPER + CTRL + RIGHT",     "Next tab in group",       hl.dsp.group.next())
bind("SUPER + ALT + mouse_down", nil, hl.dsp.group.next())
bind("SUPER + ALT + mouse_up",   nil, hl.dsp.group.prev())
for i = 1, 5 do
    bind("SUPER + ALT + code:" .. (i + 9), i == 1 and "Go to tab 1–5 in group" or nil, hl.dsp.group.active({ index = i }))
end

---------------------------------------------------------------- WORKSPACES
group("Workspaces")
for i = 1, 10 do
    local key = "code:" .. (i + 9)   -- the number row, whatever the keyboard layout
    local first = i == 1
    bind("SUPER + " .. key,               first and "Go to workspace 1–10" or nil, hl.dsp.focus({ workspace = i }))
    bind("SUPER + SHIFT + " .. key,       first and "Move window to workspace 1–10" or nil, hl.dsp.window.move({ workspace = i }))
    bind("SUPER + SHIFT + ALT + " .. key, first and "Move window to workspace (stay here)" or nil, hl.dsp.window.move({ workspace = i, follow = false }))
end
bind("SUPER + TAB",            "Next workspace",     hl.dsp.focus({ workspace = "m+1" }))
bind("SUPER + SHIFT + TAB",    "Previous workspace", hl.dsp.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + TAB",     "Last workspace",     hl.dsp.focus({ workspace = "previous_per_monitor" }))
bind("SUPER + mouse_down",     "Next workspace (scroll)",     hl.dsp.focus({ workspace = "m+1" }))
bind("SUPER + mouse_up",       "Previous workspace (scroll)", hl.dsp.focus({ workspace = "m-1" }))
bind("SUPER + S",              "Scratchpad",                  hl.dsp.workspace.toggle_special("scratchpad"))
bind("SUPER + ALT + S",        "Send window to scratchpad",   hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
bind("SUPER + grave",          "Drop-down terminal",          DO .. "qconsole")
bind("SUPER + SHIFT + grave",  "Send window to drop-down",    hl.dsp.window.move({ workspace = "special:qconsole", follow = false }))
for dir, name in pairs({ l = "LEFT", r = "RIGHT", u = "UP", d = "DOWN" }) do
    bind("SUPER + SHIFT + ALT + " .. name,  "Move workspace to monitor " .. name:lower(), hl.dsp.workspace.move({ monitor = dir }))
    bind("SUPER + SHIFT + CTRL + " .. name, "Move window to monitor " .. name:lower(),    hl.dsp.window.move({ monitor = dir }))
end

---------------------------------------------------------------- MEDIA
group("Media")
local vol  = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ "
local bri  = "brightnessctl -q set "
local osd  = " && " .. QS .. "brightness"
bind("XF86AudioRaiseVolume",          "Volume up",   vol .. "5%+", { locked = true, repeating = true })
bind("XF86AudioLowerVolume",          "Volume down", vol .. "5%-", { locked = true, repeating = true })
bind("ALT + XF86AudioRaiseVolume",    "Volume up (1%)",   vol .. "1%+", { locked = true, repeating = true })
bind("ALT + XF86AudioLowerVolume",    "Volume down (1%)", vol .. "1%-", { locked = true, repeating = true })
bind("XF86AudioMute",                 "Mute",            "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",   { locked = true })
bind("XF86AudioMicMute",              "Mute microphone", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", { locked = true })
bind("SHIFT + XF86AudioMute",         "Switch audio output", DO .. "audio-next", { locked = true })
bind("XF86MonBrightnessUp",           "Brightness up",   bri .. "5%+" .. osd, { locked = true, repeating = true })
bind("XF86MonBrightnessDown",         "Brightness down", bri .. "5%-" .. osd, { locked = true, repeating = true })
bind("ALT + XF86MonBrightnessUp",     "Brightness up (1%)",   bri .. "1%+" .. osd, { locked = true, repeating = true })
bind("ALT + XF86MonBrightnessDown",   "Brightness down (1%)", bri .. "1%-" .. osd, { locked = true, repeating = true })
bind("SHIFT + XF86MonBrightnessUp",   "Brightness max", bri .. "100%" .. osd, { locked = true })
bind("SHIFT + XF86MonBrightnessDown", "Brightness min", bri .. "1%" .. osd,   { locked = true })
bind("XF86KbdBrightnessUp",           "Keyboard light up",   DO .. "kbd up",   { locked = true, repeating = true })
bind("XF86KbdBrightnessDown",         "Keyboard light down", DO .. "kbd down", { locked = true, repeating = true })
bind("CTRL + XF86MonBrightnessUp",    nil, DO .. "kbd up",   { locked = true, repeating = true })
bind("CTRL + XF86MonBrightnessDown",  nil, DO .. "kbd down", { locked = true, repeating = true })
bind("XF86AudioNext",                 "Next track",     "playerctl next",       { locked = true })
bind("ALT + XF86AudioPlay",           "Next track",     "playerctl next",       { locked = true })
bind("XF86AudioPause",                "Play / pause",   "playerctl play-pause", { locked = true })
bind("XF86AudioPlay",                 "Play / pause",   "playerctl play-pause", { locked = true })
bind("XF86AudioPrev",                 "Previous track", "playerctl previous",   { locked = true })
bind("ALT + SHIFT + XF86AudioPlay",   "Previous track", "playerctl previous",   { locked = true })
bind("XF86Eject",                     "Eject",          "eject",                { locked = true })

---------------------------------------------------------------- write the list for Lumen's Keys tab
local function esc(s) return (s:gsub('\\', '\\\\'):gsub('"', '\\"')) end
local out = {}
for _, b in ipairs(list) do
    out[#out + 1] = string.format('{"section":"%s","keys":"%s","desc":"%s"}', esc(b[1]), esc(b[2]), esc(b[3]))
end
os.execute("mkdir -p '" .. HOME .. "/.cache/lumen'")
local f = io.open(HOME .. "/.cache/lumen/keybinds.json", "w")
if f then f:write("[" .. table.concat(out, ",\n") .. "]\n"); f:close() end
