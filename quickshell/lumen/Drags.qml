pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Extras for dragging windows: zones, tabs, throwing, shaking and swapping. Hyprland does the dragging as always and this only watches:
// it looks at the mouse while a button is down, 30 times a second, and says over what the window is. With no button down nothing runs.
// Each extra switches itself on with use(). It works with any way of dragging, also by an app's own title bar.
Singleton {
    id: root
    property var users: ({})
    readonly property bool on: Object.keys(users).length > 0
    function use(id, v) { const o = Object.assign({}, users); if (v) o[id] = true; else delete o[id]; users = o; say() }

    // ---------- zones: [x, y, width, height] as parts of the screen, without the island's room ----------
    property var zones: []
    readonly property var clean: l => (Array.isArray(l) ? l : []).filter(z => Array.isArray(z) && z.length === 4 && z.every(n => typeof n === "number" && n >= 0 && n <= 1) && z[2] >= 0.05 && z[3] >= 0.05 && z[0] + z[2] <= 1.001 && z[1] + z[3] <= 1.001).slice(0, 16)
    function setZones(l) { zones = clean(l); file.setText(JSON.stringify(zones) + "\n"); say() }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/zones.json"; printErrors: false; watchChanges: true; blockLoading: true
        onFileChanged: reload()
        onLoaded: { try { root.zones = root.clean(JSON.parse(text())) } catch (e) { console.warn("lumen: bad zones.json", e) } root.say() }
    }

    // ---------- what Hyprland is told ----------
    readonly property string stop: `for _, b in ipairs(_lumen_drag or {}) do pcall(function() b:set_enabled(false) end) end _lumen_drag = {} if _lumen_dragt then _lumen_dragt:set_enabled(false) _lumen_dragt = nil end _lumen_swap = nil `
    readonly property string lua: `
local TABS, SHAKE, THROW, ZONES, SHIFT = ${!!users.tabdrag}, ${!!users.shakewin}, ${!!users.throwwin}, ${!!users.zones && zones.length > 0}, ${Extras.opt("zones", "when") === "shift"}
local Z = { ${zones.map(z => "{ " + z.join(", ") + " }").join(", ")} }
local STEP, s = 33, nil
local function say(t) hl.dispatch(hl.dsp.event("lumen:drag:" .. t)) end
local function int(n) return math.floor(n + 0.5) end
local function room(m) local r = m.reserved return m.x + r.left + 12, m.y + r.top + 12, m.width / m.scale - r.left - r.right - 24, m.height / m.scale - r.top - r.bottom - 24 end
local function zone(m, z) local x, y, w, h = room(m) return int(x + z[1] * w + 4), int(y + z[2] * h + 4), int(z[3] * w - 8), int(z[4] * h - 8) end
local function inside(w, c) return c.x >= w.at.x and c.x < w.at.x + w.size.x and c.y >= w.at.y and c.y < w.at.y + w.size.y end
local function seen(w) local m = w.monitor return w.mapped and not w.hidden and m and w.workspace and (w.pinned or w.workspace.special or (m.active_workspace and m.active_workspace.id == w.workspace.id)) end
-- the window under the mouse: floating ones are above, then the one used last
local function under(c, but) local b for _, w in ipairs(hl.get_windows()) do if w.address ~= but and seen(w) and inside(w, c) and (not b or (w.floating and not b.floating) or (w.floating == b.floating and w.focus_history_id < b.focus_history_id)) then b = w end end return b end
local function box(m, x, y, w, h) return m.name .. ":" .. int(x - m.x) .. "," .. int(y - m.y) .. "," .. int(w) .. "," .. int(h) end
local function over(k) if k ~= s.k then s.k = k say("over:" .. k) end end
local function put(w, x, y, wd, ht) if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable", window = w })) end hl.dispatch(hl.dsp.window.resize({ x = wd, y = ht, window = w })) hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w })) end
local function look()
    if not s then return end
    local c = hl.get_cursor_pos() if not c then return end
    s.n = s.n + 1 s.past[#s.past + 1] = { c.x, c.y } if #s.past > 5 then table.remove(s.past, 1) end
    if s.swap then
        local src = hl.get_window("address:" .. s.swap) if not src then return end
        local t = under(c, nil) s.to = t and t.address ~= s.swap and t.address or nil
        over((s.to and "swap:" .. box(t.monitor, t.at.x, t.at.y, t.size.x, t.size.y) or "swap:-:0,0,0,0") .. ":" .. box(src.monitor, src.at.x, src.at.y, src.size.x, src.size.y)) return
    end
    if not s.win then
        if math.abs(c.x - s.x) + math.abs(c.y - s.y) < 12 then return end
        -- it goes with the mouse, and stays the same size: then it's being dragged. (A tiled one floats meanwhile.)
        local w, r = hl.get_active_window(), s.ref
        s.ref = w and { a = w.address, x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y, cx = c.x, cy = c.y }
        if r and w and r.a == w.address and math.abs(c.x - r.cx) + math.abs(c.y - r.cy) < 5 then s.ref = r end
        if w and r and s.ref ~= r and r.a == w.address and w.floating and w.fullscreen == 0 and w.size.x == r.w and w.size.y == r.h and math.abs(w.at.x - r.x - c.x + r.cx) + math.abs(w.at.y - r.y - c.y + r.cy) < 5 then s.win = w.address s.turns = {} s.lx = c.x s.dir = 0 s.from = c.x
        elseif s.n > 20 then _lumen_dragt:set_enabled(false) _lumen_dragt = nil s = nil end       -- text is being marked, or something in an app is dragged
        return
    end
    if SHAKE then
        if math.abs(c.x - s.lx) > 4 then local d = c.x > s.lx and 1 or -1 if d ~= s.dir then if s.dir ~= 0 and math.abs(s.lx - s.from) > 90 then table.insert(s.turns, s.n) end s.dir = d s.from = s.lx end end
        s.lx = c.x while s.turns[1] and s.n - s.turns[1] > 26 do table.remove(s.turns, 1) end
        if #s.turns >= 3 then s.turns = {} _lumen_shook(s.win) end
    end
    local m, k = hl.get_monitor_at_cursor(), "" if not m then return end
    if ZONES and (not SHIFT or hl.is_key_down("Shift_L") or hl.is_key_down("Shift_R")) then
        s.zone = nil local l = {}
        for i, z in ipairs(Z) do local x, y, w, h = zone(m, z) l[i] = int(x - m.x) .. "," .. int(y - m.y) .. "," .. w .. "," .. h if c.x >= x and c.x < x + w and c.y >= y and c.y < y + h and (not s.zone or Z[i][3] * Z[i][4] < Z[s.zone][3] * Z[s.zone][4]) then s.zone = i end end
        s.mon = m.name k = "zones:" .. m.name .. ":" .. table.concat(l, ";") .. ":" .. (s.zone or 0)
    else
        s.zone = nil
        if TABS then
            local t = under(c, s.win) s.tab = nil
            if t and not t.workspace.special and t.fullscreen == 0 and c.y < t.at.y + math.min(110, t.size.y * 0.3) then s.tab = t.address k = "tabs:" .. box(t.monitor, t.at.x, t.at.y, t.size.x, t.size.y) end
        end
    end
    over(k)
end
-- the last tab left is a window like any other. Only of tabs that were made by dropping: a group of one can also be somebody's own
_lumen_alone = function() for a in pairs(_lumen_made or {}) do local w = hl.get_window("address:" .. a) if not w or not w.group then _lumen_made[a] = nil elseif w.group.size == 1 then _lumen_made[a] = nil hl.dispatch(hl.dsp.group.toggle({ window = w })) end end end
-- others on the workspace go where hidden windows are, and shaking it again brings them back
_lumen_shook = function(a)
    local w = hl.get_window("address:" .. a) if not w then return end
    if _lumen_away then local n = 0 for _, o in ipairs(_lumen_away) do local x = hl.get_window("address:" .. o) if x and x.workspace and x.workspace.name == "special:minimized" then n = n + 1 hl.dispatch(hl.dsp.window.move({ workspace = tostring(hl.get_active_workspace().id), follow = false, window = x })) end end _lumen_away = nil if n > 0 then say("back:" .. n) return end end
    local l, ws, tabs = {}, hl.get_active_workspace(), {} for _, o in ipairs(w.group and w.group.members or {}) do tabs[o.address] = true end
    for _, o in ipairs(hl.get_workspace_windows(ws)) do if o.address ~= a and not tabs[o.address] and not o.pinned then l[#l + 1] = o.address end end
    for _, o in ipairs(l) do hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:" .. o })) end
    if #l > 0 then _lumen_away = l say("away:" .. #l) end
end
-- thrown: a tiled window goes as far that way as there are others, a floating one to the edge
local function throw(w, vx, vy)
    local flat = math.abs(vx) > math.abs(vy) local d = flat and (vx > 0 and "r" or "l") or (vy > 0 and "d" or "u")
    if not w.floating then
        for i = 1, 4 do local more = false
            for _, o in ipairs(hl.get_workspace_windows(w.workspace)) do if o.address ~= w.address and not o.floating and ((d == "l" and o.at.x < w.at.x - 4) or (d == "r" and o.at.x > w.at.x + 4) or (d == "u" and o.at.y < w.at.y - 4) or (d == "d" and o.at.y > w.at.y + 4)) then more = true end end
            if not more then break end hl.dispatch(hl.dsp.window.move({ direction = d, window = w })) end
        return
    end
    local x, y, wd, ht = room(w.monitor) local nx, ny, big = w.at.x, w.at.y, math.max(math.abs(vx), math.abs(vy))
    if math.abs(vx) > big * 0.45 then nx = vx > 0 and x + wd - w.size.x or x end
    if math.abs(vy) > big * 0.45 then ny = vy > 0 and y + ht - w.size.y or y end
    hl.dispatch(hl.dsp.window.move({ x = int(math.max(x, math.min(x + wd - w.size.x, nx))), y = int(math.max(y, math.min(y + ht - w.size.y, ny))), window = w }))
end
local function begin() if _lumen_dragt then _lumen_dragt:set_enabled(false) end local c = hl.get_cursor_pos() s = { n = 0, x = c.x, y = c.y, past = {}, k = "" } _lumen_dragt = hl.timer(look, { timeout = STEP, type = "repeat" }) end
local function down() if not (s and s.swap) then begin() end end
_lumen_swap = function() begin() local w = under(hl.get_cursor_pos(), nil) if w and w.fullscreen == 0 then s.swap = w.address look() end end
local function up()
    if _lumen_dragt then _lumen_dragt:set_enabled(false) _lumen_dragt = nil end
    local d = s s = nil if not d then return end
    if d.k ~= "" then say("over:") end
    if d.swap then
        local a, b = hl.get_window("address:" .. d.swap), d.to and hl.get_window("address:" .. d.to) if not a or not b then return end
        if not a.floating and not b.floating then hl.dispatch(hl.dsp.window.swap({ window = a, target = b })) return end
        if a.floating and b.floating then local ax, ay, aw, ah, bx, by, bw, bh = a.at.x, a.at.y, a.size.x, a.size.y, b.at.x, b.at.y, b.size.x, b.size.y put(a, bx, by, bw, bh) put(b, ax, ay, aw, ah) return end
        local f, t = a.floating and a or b, a.floating and b or a local x, y, w, h = f.at.x, f.at.y, f.size.x, f.size.y       -- one of each: the floating one takes the tile, and the other its place
        hl.dispatch(hl.dsp.window.float({ action = "disable", window = f })) hl.dispatch(hl.dsp.window.swap({ window = f, target = t })) put(t, x, y, w, h) return
    end
    if not d.win then return end
    local c, o = hl.get_cursor_pos(), d.past[1]
    local vx, vy = 0, 0 if c and o then vx = (c.x - o[1]) / (STEP * #d.past) vy = (c.y - o[2]) / (STEP * #d.past) end
    -- Hyprland puts it down first
    hl.timer(function()
        local w = hl.get_window("address:" .. d.win) if not w then return end
        if d.zone and Z[d.zone] then local m = hl.get_monitor(d.mon) if m then local x, y, wd, ht = zone(m, Z[d.zone]) put(w, x, y, wd, ht) hl.dispatch(hl.dsp.focus({ window = w })) end
        elseif d.tab then
            local t = hl.get_window("address:" .. d.tab) if not t or (w.group and t.group and w.group == t.group) then return end
            if not t.group then hl.dispatch(hl.dsp.group.toggle({ window = t })) end
            if t.group then t.group:add(w) _lumen_made = _lumen_made or {} _lumen_made[w.address] = true _lumen_made[t.address] = true hl.dispatch(hl.dsp.focus({ window = w })) end
        elseif THROW and math.sqrt(vx * vx + vy * vy) > 1.2 then throw(w, vx, vy) end
        if TABS then _lumen_alone() end
    end, { timeout = 45, type = "oneshot" })
end
_lumen_drag[1] = hl.bind("mouse:272", down, { non_consuming = true, ignore_mods = true, description = "Dragging a window" })
_lumen_drag[2] = hl.bind("mouse:272", up, { non_consuming = true, ignore_mods = true, release = true, description = "A window let go" })`
    property bool told: false
    function say() { soon.restart() }
    Timer { id: soon; interval: 40; onTriggered: if (root.on) { root.told = true; Binds.run(root.stop + root.lua) } else if (root.told) { root.told = false; root.over = null; Binds.run(root.stop) } }
    readonly property string when: Extras.opt("zones", "when")
    onWhenChanged: if (on) say()
    Connections { target: Binds; enabled: root.on; function onReloaded() { root.say() } function onTold(what, rest) { if (what === "drag") root.hear(rest) } }

    // ---------- what it says back ----------
    property var over: null          // { kind, screen, boxes: [[x, y, w, h]], at }
    function hear(t) {
        const p = t.split(":"), boxes = s => s.split(";").map(b => b.split(",").map(Number)).filter(b => b.length === 4 && b.every(isFinite));
        if (p[0] === "away") { Action.show("visibility_off", p[1] === "1" ? "The other one is hidden" : "The others are hidden"); return }
        if (p[0] === "back") { Action.show("visibility", "And back"); return }
        if (p[0] !== "over") return;
        if (p[1] === "zones") over = { kind: "zones", screen: p[2], boxes: boxes(p[3] ?? ""), at: Number(p[4]) - 1 };
        else if (p[1] === "tabs") over = { kind: "tabs", screen: p[2], boxes: boxes(p[3] ?? ""), at: 0 };
        else if (p[1] === "swap") over = { kind: "swap", screen: p[2] === "-" ? p[4] : p[2], from: p[4], source: boxes(p[5] ?? "")[0] ?? null, boxes: p[2] === "-" ? [] : boxes(p[3]), at: 0 };
        else over = null;
    }
    LazyLoader { active: root.over !== null; DragHint {} }
}
