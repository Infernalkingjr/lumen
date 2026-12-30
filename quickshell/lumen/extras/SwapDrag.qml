import QtQuick
import Quickshell
import ".."

// Drag from one window to another and they change places. The windows stay where they are until then. See Drags.qml
Scope {
    Component.onCompleted: Drags.use("swapdrag", true)
    Component.onDestruction: Drags.use("swapdrag", false)
    HotKey { extra: "swapdrag"; opt: "drag"; name: "Swap two windows (drag)"; key: Extras.opt("swapdrag", "mods") + "mouse:272"; lua: "function() if _lumen_swap then _lumen_swap() end end" }
}
