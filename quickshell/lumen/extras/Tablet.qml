import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Hyprland's own settings for drawing tablets. What they were is kept in Hyprland, and put back when this goes off
Scope {
    id: root
    readonly property string part: Extras.opt("tablet", "part")
    readonly property var mon: Hyprland.focusedMonitor
    readonly property var region: { const k = part === "most" ? 0.75 : part === "half" ? 0.5 : 0; if (!k || !mon) return [0, 0, 0, 0]; const w = mon.width / (mon.scale || 1), h = mon.height / (mon.scale || 1); return [w * (1 - k) / 2, h * (1 - k) / 2, w * k, h * k].map(Math.round) }
    readonly property string set: `hl.config({ input = { tablet = { output = "${part === "all" ? "" : "current"}", transform = ${Extras.opt("tablet", "turn")}, left_handed = ${Extras.opt("tablet", "left")}, relative_input = ${Extras.opt("tablet", "mouse")}, region_position = "${region[0]} ${region[1]}", region_size = "${region[2]} ${region[3]}" } } })`
    readonly property string keep: `if not _lumen_tablet then local g = function(k) return hl.get_config("input.tablet." .. k) end local v = function(k) local x = g(k) if type(x) == "table" then return tostring(x[1] or x.x or 0) .. " " .. tostring(x[2] or x.y or 0) end return x or "0 0" end _lumen_tablet = { output = (g("output") or ""):gsub("%[%[EMPTY%]%]", ""), transform = g("transform") or 0, left_handed = g("left_handed") or false, relative_input = g("relative_input") or false, region_position = v("region_position"), region_size = v("region_size") } end `
    function say() { Binds.run(keep + set) }
    onSetChanged: say()
    Component.onCompleted: say()
    Connections { target: Binds; function onReloaded() { root.say() } }
    Component.onDestruction: Binds.run(`if _lumen_tablet then hl.config({ input = { tablet = _lumen_tablet } }) _lumen_tablet = nil end`)
}
