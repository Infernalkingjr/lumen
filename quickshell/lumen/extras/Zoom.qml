import QtQuick
import Quickshell
import ".."

// Into the screen around the mouse with a key and the wheel. All in Hyprland itself, so it's as smooth as it can be.
Scope {
    readonly property string mods: Extras.opt("zoom", "mods")
    readonly property real most: 8
    function lua_(up) { return `function() local z = hl.get_config("cursor.zoom_factor") or 1 z = math.max(1, math.min(${most}, z * ${up ? "1.5" : "0.667"})) if z < 1.05 then z = 1 end hl.config({ cursor = { zoom_factor = z } }) end` }
    HotKey { extra: "zoom"; opt: "in"; name: "Zoom in"; key: mods + "mouse_up"; lua: lua_(true) }
    HotKey { extra: "zoom"; opt: "out"; name: "Zoom out"; key: mods + "mouse_down"; lua: lua_(false) }
    Component.onDestruction: Binds.run("hl.config({ cursor = { zoom_factor = 1 } })")
}
