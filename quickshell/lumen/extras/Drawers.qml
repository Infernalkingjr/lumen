import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Three drawers over everything: chat, music and notes. A key slides one in and out, and with Shift it puts a window in it.
Scope {
    id: root
    readonly property var names: ({ chat: "Chat", music: "Music", notes: "Notes" })
    // room around it, so it looks like something that lies on top
    readonly property string room: `for _, d in ipairs({ "chat", "music", "notes" }) do hl.workspace_rule({ workspace = "special:" .. d, gaps_out = { top = 90, right = 170, bottom = 70, left = 170 } }) end`
    Component.onCompleted: Binds.run(room)
    Connections { target: Binds; function onReloaded() { Binds.run(root.room) } }
    // switched off, not only restarted: nobody could reach what's still in there
    Component.onDestruction: if (!Extras.on("drawers")) Binds.run(`for _, d in ipairs({ "chat", "music", "notes" }) do for _, w in ipairs(hl.get_workspace_windows("special:" .. d) or {}) do hl.dispatch(hl.dsp.window.move({ workspace = tostring(hl.get_active_workspace().id), follow = false, window = w })) end end`)
    property var waiting: null       // { drawer, app, until }
    function toggle(d) {
        Binds.run(`local w = hl.get_workspace("special:${d}") if w and w.windows > 0 then hl.dispatch(hl.dsp.workspace.toggle_special("${d}")) else hl.dispatch(hl.dsp.event("lumen:drawer:${d}")) end`);
    }
    // nothing in it: its app, the open one or a new one
    function fill(d) {
        const app = Extras.opt("drawers", d + "app"), e = Action.app(app);
        if (!e) { Action.show("inbox", names[d] + " is empty"); return }
        const t = Hyprland.toplevels.values.find(t => Hidden.entry(t)?.id === e.id);
        if (t) { put(t.address, d); return }
        waiting = { drawer: d, app: e.id }; give.restart(); Picks.run(e);
    }
    function put(address, d) { if (Hidden.ok(address)) Binds.run(`hl.dispatch(hl.dsp.window.move({ workspace = "special:${d}", follow = false, window = "address:0x${address}" })) local s = hl.get_active_special_workspace() if not s or s.name ~= "special:${d}" then hl.dispatch(hl.dsp.workspace.toggle_special("${d}")) end`) }
    Timer { id: give; interval: 15000; onTriggered: root.waiting = null }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "openwindow" || !root.waiting) return;
            const p = e.data.split(",");
            if (DesktopEntries.heuristicLookup(p[2])?.id !== root.waiting.app) return;
            const d = root.waiting.drawer; root.waiting = null; root.put(p[0].replace(/^0x/, ""), d);
        }
    }
    Connections { target: Binds; function onTold(what, rest) { if (what === "drawer" && root.names[rest]) root.fill(rest); else if (what === "drawerin" && root.names[rest]) Action.show("inbox", "In " + root.names[rest]) } }
    component Drawer: Scope {
        id: one
        property string d
        readonly property string k: Extras.opt("drawers", d)
        HotKey { extra: "drawers"; opt: one.d; name: root.names[one.d] + " drawer"; onDown: root.toggle(one.d) }
        HotKey { extra: "drawers"; opt: one.d + "in"; name: "This window into " + root.names[one.d].toLowerCase(); key: one.k && !one.k.includes("SHIFT") ? one.k.replace("code:", "SHIFT + code:") : ""
                 onDown: Binds.run(`local w = hl.get_active_window() if w then local out = w.workspace.name == "special:${one.d}" hl.dispatch(hl.dsp.window.move({ workspace = out and tostring(hl.get_active_workspace().id) or "special:${one.d}", follow = false, window = w })) if not out then hl.dispatch(hl.dsp.event("lumen:drawerin:${one.d}")) end end`) }
    }
    Drawer { d: "chat" }
    Drawer { d: "music" }
    Drawer { d: "notes" }
}
