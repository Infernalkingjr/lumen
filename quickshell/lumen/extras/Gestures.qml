import QtQuick
import Quickshell
import ".."

// Fingers on the touchpad do what you pick. Hyprland knows them, and forgets them when it reloads.
Scope {
    id: root
    readonly property var kinds: [["up3", 3, "up"], ["down3", 3, "down"], ["up4", 4, "up"], ["down4", 4, "down"], ["in4", 4, "pinchin"], ["out4", 4, "pinchout"]]
    readonly property string want: kinds.filter(k => Extras.opt("gestures", k[0]) !== "").map(k => k[0]).join(" ")
    onWantChanged: say()
    Component.onCompleted: say()
    Component.onDestruction: Binds.run(clear)
    // only its own: one from somebody's config with the same fingers makes Hyprland say no, and stays
    readonly property string clear: `for _, g in ipairs(_lumen_gestures or {}) do pcall(hl.gesture, { fingers = g[1], direction = g[2], action = "unset" }) end _lumen_gestures = {} `
    function say() { Binds.run(clear + kinds.filter(k => want.split(" ").includes(k[0])).map(k => `if pcall(hl.gesture, { fingers = ${k[1]}, direction = "${k[2]}", action = function() hl.dispatch(hl.dsp.event("lumen:gesture:${k[0]}")) end }) then table.insert(_lumen_gestures, { ${k[1]}, "${k[2]}" }) end `).join("")) }
    Connections { target: Binds; function onReloaded() { root.say() } function onTold(what, rest) { if (what === "gesture") Action.act(Extras.opt("gestures", rest) ?? "") } }
}
