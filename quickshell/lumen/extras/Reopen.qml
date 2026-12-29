import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// The last window you closed opens again, on its workspace and in its place. What was in it is gone: only the app can bring that back.
Scope {
    id: root
    property var known: ({})         // address → what it was
    property var closed: []          // the newest last
    property var waiting: null
    function note(t) {
        const o = t?.lastIpcObject; if (!t || !o?.size) return;
        const e = Hidden.entry(t); if (!e) return;
        known[t.address] = { id: e.id, name: Hidden.name(t), cls: o.class, ws: t.workspace?.id ?? 1, floating: !!o.floating, at: o.at, size: o.size };
    }
    function all() { for (const t of Hyprland.toplevels.values) note(t) }
    Component.onCompleted: { Hyprland.refreshToplevels(); look.restart() }
    Timer { id: look; interval: 400; onTriggered: root.all() }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            const a = e.data.split(",")[0].replace(/^0x/, "");
            if (e.name === "closewindow") { root.all(); const k = root.known[a]; delete root.known[a]; if (k && k.ws > 0) root.closed = [...root.closed, k].slice(-20) }
            else if (e.name === "openwindow") {
                const w = root.waiting; look.restart(); Hyprland.refreshToplevels();
                if (!w || e.data.split(",")[2] !== w.cls) return;
                root.waiting = null; give.stop();
                const at = `window = "address:0x${a}"`; let lua = `hl.dispatch(hl.dsp.window.move({ workspace = "${w.ws}", follow = true, ${at} })) `;
                if (w.floating) lua += `hl.dispatch(hl.dsp.window.float({ action = "enable", ${at} })) hl.dispatch(hl.dsp.window.resize({ x = ${w.size[0]}, y = ${w.size[1]}, ${at} })) hl.dispatch(hl.dsp.window.move({ x = ${w.at[0]}, y = ${w.at[1]}, ${at} }))`;
                Binds.run(lua);
            } else if (["changefloatingmode", "movewindow", "activewindowv2", "focusedmon"].includes(e.name)) { Hyprland.refreshToplevels(); look.restart() }
        }
    }
    Timer { id: give; interval: 15000; onTriggered: root.waiting = null }
    function again() {
        const w = closed[closed.length - 1]; closed = closed.slice(0, -1);
        const e = w && Action.app(w.id);
        if (!e) { Action.show("undo", "Nothing was closed"); return }
        waiting = w; give.restart(); Picks.run(e); Action.show("undo", w.name + " is back, but empty");
    }
    HotKey { extra: "reopen"; name: "Open the last closed window"; onDown: root.again() }
    Connections { target: Action; function onAsked(what) { if (what === "reopen") root.again() } }
}
