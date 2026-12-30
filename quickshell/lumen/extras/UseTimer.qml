import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

// Says `due` after so many minutes in front of the screen. A break of three minutes starts it over, and it waits for games, films, calls and the focus timer
Scope {
    id: root
    property int every: 60           // minutes
    property bool rests: true        // a break starts it over
    property bool open: false        // what it asked for is still there
    property bool can: true
    property int used: 0             // half minutes
    signal due()
    readonly property bool busy: Game.on || Focus.quiet || Lumen.dnd || Sys.locked || Sys.micUsers.length > 0 || (Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false) || Extras.on("quietclass") && Classes.inClass
    IdleMonitor { id: away; timeout: 180; respectInhibitors: true; onIsIdleChanged: if (isIdle && root.rests) root.used = 0 }
    Timer { interval: 30000; repeat: true; running: !away.isIdle && !Sys.locked && !root.open; onTriggered: if (++root.used >= root.every * 2 && !root.busy && root.can && !School.nudges.length) { root.used = 0; root.due() } }
}
