import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."
import "../TimeRules.js" as Rules

// Reading mode: the whole screen warm and plain like paper, and the island out of the way. With a shader of Hyprland's
Scope {
    id: root
    property bool on: false
    property bool hid: false         // the island was hidden from here
    readonly property string keep: Quickshell.env("HOME") + "/.cache/lumen/shader-before-reading"
    function command(on) { const h = new Date().getHours(); return ["bash", Quickshell.shellDir + "/extras/read.sh", on ? "on" : "off", Quickshell.shellDir + "/extras/read.frag", keep, Extras.on("bedgrey") && Rules.between(h, Extras.opt("bedgrey", "from"), Extras.opt("bedgrey", "to")) ? "grey" : ""] }
    function act() { if (proc.running) { proc.again = true; return } proc.command = command(on); proc.running = true }
    onOnChanged: {
        act(); Extras.dot("reading", on ? { icon: "menu_book", tone: "yellow", what: "read" } : null);
        if (on && Extras.opt("reading", "island") && !Lumen.islandHidden) { Lumen.islandHidden = true; hid = true } else if (!on && hid) { Lumen.islandHidden = false; hid = false }
    }
    Component.onCompleted: act()       // one that was left on goes away
    Component.onDestruction: { Quickshell.execDetached(command(false)); Extras.dot("reading", null); if (hid) Lumen.islandHidden = false }
    Process { id: proc; property bool again: false; onExited: if (again) { again = false; Qt.callLater(root.act) } }
    Connections { target: Extras; function onAct(id) { if (id === "reading") root.on = !root.on } }
    Connections { target: Hyprland; enabled: root.on; function onRawEvent(e) { if (e.name === "configreloaded") root.act() } }
}
