import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// The windows on this workspace fall down, land on each other and can be thrown. Again ends it: floating ones are back where they were, and tiled
// ones are tiled again. With three or more of those Hyprland builds its tiles anew, so not each of them gets its old place.
// Hyprland works it out 60 times a second, but only while something moves: once all of them lie still it stops, and starts again when you take one.
Scope {
    id: root
    readonly property string back: `local G = _lumen_grav if G then _lumen_grav = nil if G.t then G.t:set_enabled(false) end for _, b in ipairs(G.binds) do b:set_enabled(false) end
        for _, a in ipairs(G.list) do local w, o = hl.get_window("address:" .. a), G.b[a] if w then hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_anim", value = "unset" })) if o.tiled then hl.dispatch(hl.dsp.window.float({ action = "disable", window = w })) else hl.dispatch(hl.dsp.window.resize({ x = o.w0, y = o.h0, window = w })) hl.dispatch(hl.dsp.window.move({ x = o.x0, y = o.y0, window = w })) end end end
        -- tiles come back in another order: each one changes places with the one that has its spot
        for _, a in ipairs(G.list) do local w, o = hl.get_window("address:" .. a), G.b[a] if w and o.tiled then for _, c in ipairs(G.list) do local v = hl.get_window("address:" .. c) if v and c ~= a and G.b[c].tiled and math.abs(v.at.x - o.x0) + math.abs(v.at.y - o.y0) < 12 then hl.dispatch(hl.dsp.window.swap({ window = w, target = v })) break end end end end
        end `
    readonly property string lua_: `if _lumen_grav then ${back} return end
local ws, m = hl.get_active_workspace(), hl.get_active_monitor() if not ws or not m then return end
local r = m.reserved local L, T, R, B = m.x + r.left + 6, m.y + r.top, m.x + m.width / m.scale - r.right - 6, m.y + m.height / m.scale - r.bottom - 6
local G = { b = {}, list = {}, binds = {}, still = 0, down = false } _lumen_grav = G
local DT = 0.016
local function wake() G.still = 0 if not G.t then G.t = hl.timer(function() if _lumen_grav == G then G.step() end end, { timeout = 16, type = "repeat" }) end end
local function add(w)
    if G.b[w.address] or w.pinned or #G.list >= 14 then return end if w.fullscreen ~= 0 then hl.dispatch(hl.dsp.window.fullscreen({ action = "unset", window = w })) end
    local o = { tiled = not w.floating, x0 = w.at.x, y0 = w.at.y, w0 = w.size.x, h0 = w.size.y } o.w = math.floor(math.min(o.w0, (R - L) * 0.4)) o.h = math.floor(math.min(o.h0, (B - T) * 0.36))
    o.x = math.max(L, math.min(R - o.w, o.x0 + (o.w0 - o.w) / 2)) o.y = o.y0 o.vx = math.random(-260, 260) o.vy = 0 G.b[w.address] = o G.list[#G.list + 1] = w.address
end
local function put(w, o) local x, y = math.floor(o.x + 0.5), math.floor(o.y + 0.5) if x ~= o.sx or y ~= o.sy then o.sx = x o.sy = y hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w })) end end
local function float() for _, a in ipairs(G.list) do local w, o = hl.get_window("address:" .. a), G.b[a] if w and not o.sx then hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = "no_anim", value = "1" })) if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable", window = w })) end hl.dispatch(hl.dsp.window.resize({ x = o.w, y = o.h, window = w })) put(w, o) end end end
G.more = function() for _, w in ipairs(hl.get_workspace_windows(ws)) do add(w) end float() wake() end
G.step = function()
    local on, busy = {}, G.down
    for _, a in ipairs(G.list) do local w = hl.get_window("address:" .. a) if w and w.workspace and w.workspace.id == ws.id then local o = G.b[a] o.win = w o.w = w.size.x o.h = w.size.y on[#on + 1] = o end end
    local act = hl.get_active_window()
    for _, o in ipairs(on) do o.held = false
        if G.down and act and act.address == o.win.address and (o.took or math.abs(o.win.at.x - o.sx) + math.abs(o.win.at.y - o.sy) > 3) then o.took = true o.held = true
            local vx, vy = (o.win.at.x - o.x) / DT, (o.win.at.y - o.y) / DT o.vx = o.vx * 0.7 + vx * 0.3 o.vy = o.vy * 0.7 + vy * 0.3 o.x = o.win.at.x o.y = o.win.at.y o.sx = o.x o.sy = o.y
        elseif o.took then o.took = nil o.vx = math.max(-3500, math.min(3500, o.vx)) o.vy = math.max(-3500, math.min(3500, o.vy)) end end
    table.sort(on, function(a, b) return a.y + a.h > b.y + b.h end)
    for _, o in ipairs(on) do if not o.held then
        o.vy = o.vy + 3200 * DT local x, y, foot, land = o.x + o.vx * DT, o.y + o.vy * DT, o.y + o.h, nil
        if x < L then x = L o.vx = -o.vx * 0.45 elseif x + o.w > R then x = R - o.w o.vx = -o.vx * 0.45 end
        if y + o.h >= B then land = B end
        for _, p in ipairs(on) do if p ~= o and not p.held and x + o.w > p.x + 8 and x < p.x + p.w - 8 and foot <= p.y + 14 and y + o.h >= p.y and (not land or p.y < land) then land = p.y end end
        if land then y = land - o.h if o.vy > 260 then o.vy = -o.vy * 0.32 else o.vy = 0 end o.vx = o.vx * 0.86 if math.abs(o.vx) < 14 then o.vx = 0 end end
        if math.abs(o.vx) > 0 or math.abs(y - o.y) > 0.4 then busy = true end
        o.x = x o.y = y put(o.win, o) end end
    if busy then G.still = 0 else G.still = G.still + 1 if G.still > 20 and G.t then G.t:set_enabled(false) G.t = nil end end
end
G.binds[1] = hl.bind("mouse:272", function() if _lumen_grav == G then G.down = true wake() end end, { non_consuming = true, ignore_mods = true, description = "Gravity: a window is taken" })
G.binds[2] = hl.bind("mouse:272", function() if _lumen_grav == G then G.down = false wake() end end, { non_consuming = true, ignore_mods = true, release = true, description = "Gravity: and let go" })
G.more()`
    property bool falls: false
    function flip() { falls = !falls; Binds.run(lua_) }
    HotKey { extra: "gravity"; name: "Windows fall down"; onDown: root.flip() }
    Connections { target: Extras; function onAct(id, what) { if (id === "gravity") root.flip() } }
    Connections { target: Hyprland; enabled: root.falls; function onRawEvent(e) { if (e.name === "openwindow" || e.name === "closewindow") soon.restart() } }
    Timer { id: soon; interval: 120; onTriggered: Binds.run("if _lumen_grav then _lumen_grav.more() end") }
    Component.onDestruction: Binds.run(back)
}
