pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Names for workspaces and the app that's on each: for the island and the overview, while those extras are on
Singleton {
    readonly property var names: Extras.on("spacenames") ? Extras.opt("spacenames", "names").split(",").map(n => n.trim().slice(0, 24)) : []
    readonly property bool icons: Extras.on("spaceicons")
    readonly property bool pac: Extras.on("pacman")
    function name(id) { return names[id - 1] ?? "" }
    // the last used window there says which app it is
    function app(ws) { const l = ws?.toplevels?.values ?? []; let b = null; for (const t of l) if (!b || (t.lastIpcObject?.focusHistoryID ?? 999) < (b.lastIpcObject?.focusHistoryID ?? 999)) b = t; return b ? Hidden.app(b) : "" }
}
