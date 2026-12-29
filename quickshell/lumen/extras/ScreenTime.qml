import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Counts how long each app is in front (Times.qml). Not while nobody is there, or while it's locked. A video counts: it keeps the screen on.
Scope {
    IdleMonitor { timeout: Extras.opt("screentime", "idle") * 60; respectInhibitors: true; onIsIdleChanged: Times.idle = isIdle }
    Component.onCompleted: Times.counting
    Component.onDestruction: Times.idle = false
}
