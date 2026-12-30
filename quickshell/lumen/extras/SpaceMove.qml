import QtQuick
import Quickshell
import ".."

// The workspace you're on goes to the next screen, with everything on it, and you go with it
Scope {
    id: root
    // asked in Hyprland itself: right after a move Lumen may not know yet where it is now
    readonly property string lua_: `local l, now, ws = hl.get_monitors(), hl.get_active_monitor(), hl.get_active_workspace() if not now or not ws or ws.special then return end
        if #l < 2 then hl.dispatch(hl.dsp.event("lumen:onescreen")) return end
        table.sort(l, function(a, b) return a.x < b.x or (a.x == b.x and a.y < b.y) end)
        for i, m in ipairs(l) do if m.name == now.name then hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(ws.id), monitor = l[i % #l + 1].name })) return end end`
    function move() { Binds.run(lua_) }
    Connections { target: Binds; function onTold(what) { if (what === "onescreen") Action.show("desktop_windows", "There's only one screen") } }
    HotKey { extra: "spacemove"; name: "This workspace to the next screen"; onDown: root.move() }
    Connections { target: Extras; function onAct(id, what) { if (id === "spacemove") root.move() } }
}
