import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// How far the wheel and the touchpad go, for each app. "Slower" and "Faster" are for the app in front
Scope {
    id: root
    property var speeds: ({})        // class → 0.25 to 4
    Kept { id: file; name: "scroll-speeds"; onRead: t => { const j = JSON.parse(t), o = {}; for (const a of Object.keys(j ?? {}).slice(0, 60)) if (/^[\w.+ -]{1,100}$/.test(a) && typeof j[a] === "number" && j[a] >= 0.25 && j[a] <= 4) o[a] = j[a]; root.speeds = o; root.say() } }
    readonly property string clear: `for _, r in ipairs(_lumen_scroll or {}) do r:set_enabled(false) end _lumen_scroll = {} `
    function say() { Binds.run(clear + Object.keys(speeds).map(a => `table.insert(_lumen_scroll, hl.window_rule({ match = { class = "^(${a.replace(/[.+]/g, "\\\\$&")})$" }, scroll_mouse = ${speeds[a]}, scroll_touchpad = ${speeds[a]} })) `).join("")) }
    Connections { target: Binds; function onReloaded() { root.say() } }
    Component.onDestruction: Binds.run(clear)
    readonly property var steps: [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 2.5, 3, 4]
    Connections {
        target: Extras
        function onAct(id, what) {
            if (id !== "scrollapp") return;
            const a = Hidden.app(Hyprland.activeToplevel); if (!a || !/^[\w.+ -]{1,100}$/.test(a)) { Action.show("block", "Click a window first"); return }
            const at = root.steps.indexOf(root.speeds[a] ?? 1), to = root.steps[Math.max(0, Math.min(root.steps.length - 1, (at < 0 ? 3 : at) + (what === "more" ? 1 : -1)))], o = Object.assign({}, root.speeds);
            if (to === 1) delete o[a]; else o[a] = to; root.speeds = o; file.keep(o); root.say(); Action.show("mouse", WinLog.name(a) + " scrolls " + (to === 1 ? "as usual" : "at " + to + "×"));
        }
    }
}
