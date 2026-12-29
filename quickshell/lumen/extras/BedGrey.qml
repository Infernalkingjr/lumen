import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."
import "../TimeRules.js" as Rules

// The screen loses its colours at bedtime, with a shader of Hyprland's. What shader was there before comes back in the morning.
Scope {
    id: root
    readonly property bool night: Rules.between(clock.date.getHours() + clock.date.getMinutes() / 60, Extras.opt("bedgrey", "from"), Extras.opt("bedgrey", "to"))
    readonly property string mine: Quickshell.shellDir + "/extras/" + (Extras.opt("bedgrey", "how") === "half" ? "grey-half.frag" : "grey.frag")
    readonly property string keep: Quickshell.env("HOME") + "/.cache/lumen/shader-before"
    readonly property bool want: night && !Game.on
    onWantChanged: act()
    onMineChanged: act()
    Component.onCompleted: act()
    Component.onDestruction: Quickshell.execDetached(command(false))
    function act() { if (proc.running) { proc.again = true; return } proc.command = command(want); proc.running = true }
    function command(on) { return ["bash", Quickshell.shellDir + "/extras/grey.sh", on ? "on" : "off", mine, keep] }
    Process { id: proc; property bool again: false; onExited: if (again) { again = false; Qt.callLater(root.act) } }
    // reloading its config takes the shader away
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded" && root.want) root.act() } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
