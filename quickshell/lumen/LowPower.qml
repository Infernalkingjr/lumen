pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Low power. `lumen lowpower` turns off Hyprland's blur and animations, picks the laptop's
// power saver, and puts it all back. Lumen's own animations, moving wallpapers and bars, and
// how often things are read, only look at `on`.
// It can come on by itself when the battery is low (off unless picked in Settings), and then
// goes off with the charger. Turned off by hand, it stays off until the charger was in.
Singleton {
    id: root
    property bool on: false
    property bool byItself: false
    property bool ready: false
    property bool had: false          // came on by itself since the charger was in
    property var next: []
    function toggle() { ask(on ? "off" : "on") }
    function sync() { ask("status") }
    function ask(what) { next = [...next.filter(w => w !== what), what]; step() }
    function step() {
        if (proc.running || !next.length) return;
        proc.command = [Lumen.bin, "lowpower", next[0]];
        next = next.slice(1);
        proc.running = true;
    }
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => {
            const said = out.text.trim();
            if (["on", "auto", "off"].includes(said)) { root.on = said !== "off"; root.byItself = said === "auto"; if (root.byItself) root.had = true; root.ready = true; settle.restart() }
            Qt.callLater(root.step);
        }
    }
    Component.onCompleted: sync()   // still on after the shell restarted?
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded" && root.on && !Game.on) root.ask("again") }     // game mode asks for both
    }

    readonly property bool low: Prefs.saveAt > 0 && Battery.ready && Battery.battery && Battery.unplugged && Battery.pct <= Prefs.saveAt
    // the charger and the level are told apart from each other, so wait for both
    Timer { id: settle; interval: 400; onTriggered: root.look() }
    onLowChanged: settle.restart()
    Connections { target: Battery; function onUnpluggedChanged() { if (!Battery.unplugged) root.had = false; settle.restart() } }
    function look() {
        if (!ready) return;
        if (!Battery.unplugged) { had = false; if (on && byItself) ask("off") }
        else if (low && !on && !had) { had = true; ask("auto") }
    }
}
