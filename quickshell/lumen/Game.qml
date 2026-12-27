pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Game mode. `lumen game` turns Hyprland's blur and animations off and on again
// and remembers what they were. Widgets, the moving wallpaper and notifications
// only look at `on`, so there is nothing of theirs to put back.
Singleton {
    id: root
    property bool on: false
    property var next: []
    function toggle() { ask(on ? "off" : "on") }
    function sync() { ask("status") }
    function ask(what) { next = [...next.filter(w => w !== what), what]; step() }
    function step() {
        if (proc.running || !next.length) return;
        proc.command = [Lumen.bin, "game", next[0]];
        next = next.slice(1);
        proc.running = true;
    }
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => {
            const said = out.text.trim();
            if (said === "on" || said === "off") root.on = said === "on";
            Qt.callLater(root.step);
        }
    }
    Component.onCompleted: sync()   // still on after the shell restarted?
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded" && root.on) root.ask("again") }
    }
}
