import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// Another wallpaper every so often. It only changes while the wallpaper can be seen, so it's never a change nobody watches
Scope {
    id: s
    readonly property real every: Extras.opt("slideshow", "every") * 60000
    property real since: Date.now()
    readonly property var there: Hyprland.monitors.values.map(m => m.activeWorkspace).filter(w => w)
    readonly property bool free: there.some(w => !w.toplevels.values.some(t => t.lastIpcObject.floating === false)) && !Sys.locked && !Game.on
    function look() { if (Date.now() - since < every - 2000 || !free) return; since = Date.now(); Walls.random(Extras.opt("slideshow", "still")) }
    onFreeChanged: later.restart()
    onEveryChanged: since = Date.now()
    Connections { target: Lumen; function onWallpaperChanged() { s.since = Date.now() } }        // one picked by hand gets its full time
    Connections { target: Hyprland; function onRawEvent(e) { if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "workspacev2"].includes(e.name)) ask.restart() } }
    Timer { id: ask; interval: 200; onTriggered: Hyprland.refreshToplevels() }
    Timer { id: later; interval: 1500; onTriggered: s.look() }
    SystemClock { precision: SystemClock.Minutes; onDateChanged: s.look() }
    Component.onCompleted: { Walls.count; Hyprland.refreshToplevels() }
}
