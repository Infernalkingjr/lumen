import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The window under the mouse gets more or less see-through with a key and the wheel. Hyprland can't forget a value it was told, only get
// another one, so how see-through a window is by itself is asked before it's touched the first time, and that's what it gets back.
Scope {
    id: root
    readonly property string mods: Extras.opt("seethrough", "mods")
    readonly property string step: `_lumen_seen = function(a, by) local w, o = hl.get_window("address:" .. a), _lumen_see and _lumen_see[a] if not w or not o then return end
        o.v = math.max(20, math.min(100, o.v + by)) for p, was in pairs({ opacity = o.on, opacity_inactive = o.off }) do hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = p, value = tostring(math.min(was, o.v < 100 and o.v / 100 or was)) })) end end `
    function lua_(by) { return `function() local c, b = hl.get_cursor_pos(), nil if not c then return end
        for _, w in ipairs(hl.get_windows()) do local m = w.monitor
            if w.mapped and not w.hidden and m and w.workspace and (w.pinned or w.workspace.special or (m.active_workspace and m.active_workspace.id == w.workspace.id)) and c.x >= w.at.x and c.x < w.at.x + w.size.x and c.y >= w.at.y and c.y < w.at.y + w.size.y
                and (not b or (w.floating and not b.floating) or (w.floating == b.floating and w.focus_history_id < b.focus_history_id)) then b = w end end
        if not b then return end if _lumen_see and _lumen_see[b.address] then _lumen_seen(b.address, ${by}) else hl.dispatch(hl.dsp.event("lumen:see:" .. b.address .. ":${by}")) end end` }
    HotKey { extra: "seethrough"; opt: "in"; name: "Window less see-through"; key: mods + "mouse_up"; lua: lua_(10) }
    HotKey { extra: "seethrough"; opt: "out"; name: "Window more see-through"; key: mods + "mouse_down"; lua: lua_(-10) }
    Connections {
        target: Binds
        function onTold(what, rest) {
            const p = rest.split(":"), a = p[0].replace(/^0x/, ""); if (what !== "see" || ask.running || !Hidden.ok(a) || p[1] !== "-10") return;      // it's clear already
            ask.at = p[0]; ask.command = ["hyprctl", "--batch", `getprop address:0x${a} opacity ; getprop address:0x${a} opacity_inactive`]; ask.running = true;
        }
    }
    Process {
        id: ask
        property string at
        stdout: StdioCollector { id: out }
        onExited: {
            const n = out.text.split(/\s+/).map(Number).filter(v => v > 0 && v <= 1);
            Binds.run(`${root.step} _lumen_see = _lumen_see or {} _lumen_see["${at}"] = { v = 100, on = ${n[0] ?? 1}, off = ${n[1] ?? n[0] ?? 1} } _lumen_seen("${at}", -10)`);
        }
    }
    Component.onDestruction: Binds.run("for a in pairs(_lumen_see or {}) do _lumen_seen(a, 100) end _lumen_see = nil")
}
