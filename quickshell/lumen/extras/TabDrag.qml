import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// A window let go on the top of another one becomes a tab there (see Drags.qml), and the row of tabs gets Lumen's colours. Hyprland calls it a group.
// How its row looked before is asked first, and that's what it gets back.
Scope {
    id: t
    Component.onCompleted: { Drags.use("tabdrag", true); dress() }
    Component.onDestruction: { Drags.use("tabdrag", false); Binds.run(undress) }
    function hex(c, a) { return "rgba(" + [c.r, c.g, c.b, a].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") + ")" }
    readonly property string font: Prefs.font
    readonly property string look: `hl.config({ group = { drag_into_group = 2, col = { border_active = "${hex(Theme.accent, 1)}", border_inactive = "${hex(Theme.subtext, 0.35)}" }, groupbar = { enabled = true, render_titles = true, gradients = true, height = 26, font_size = 12, font_family = ${JSON.stringify(font)}, gaps_in = 4, gaps_out = 4, indicator_height = 0, gradient_rounding = ${Prefs.corners === "square" ? 0 : 13}, gradient_round_only_edges = false, rounding = 0, middle_click_close = true,
        text_color = "${hex(Theme.accentFg, 1)}", text_color_inactive = "${hex(Theme.text, 1)}", col = { active = "${hex(Theme.accent, 1)}", inactive = "${hex(Theme.surface2, 0.95)}" } } } })`
    readonly property var keys: ["drag_into_group", "groupbar.enabled", "groupbar.render_titles", "groupbar.gradients", "groupbar.height", "groupbar.font_size", "groupbar.font_family", "groupbar.gaps_in", "groupbar.gaps_out", "groupbar.indicator_height", "groupbar.gradient_rounding", "groupbar.gradient_round_only_edges", "groupbar.rounding", "groupbar.middle_click_close",
                                 "groupbar.text_color", "groupbar.text_color_inactive", "groupbar.col.active", "groupbar.col.inactive", "col.border_active", "col.border_inactive"]
    readonly property string ask: `if not _lumen_tabs then _lumen_tabs = {} for _, k in ipairs({ ${keys.map(k => '"' + k + '"').join(", ")} }) do local v = hl.get_config("group." .. k) if v ~= nil then _lumen_tabs[k] = v end end end `
    readonly property string undress: `for k, v in pairs(_lumen_tabs or {}) do local o, last = {}, nil local at = o for p in ("group." .. k):gmatch("[^.]+") do if last then at[last] = {} at = at[last] end last = p end at[last] = v pcall(hl.config, o) end _lumen_tabs = nil`
    onLookChanged: later.restart()
    function dress() { later.restart() }
    Timer { id: later; interval: 60; onTriggered: Binds.run(t.ask + t.look) }
    Connections { target: Binds; function onReloaded() { t.dress() } }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "closewindow") alone.restart() } }
    Timer { id: alone; interval: 250; onTriggered: Binds.run("if _lumen_alone then _lumen_alone() end") }
}
