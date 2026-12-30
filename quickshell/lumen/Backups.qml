pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The backup button (extras/Backup.qml): copies the folders you picked to a place you picked. What it writes over is kept in "old"
Singleton {
    id: root
    property var last: null          // { at, to, files }
    readonly property var from: Extras.opt("backup", "from").split(",").map(x => x.trim()).filter(x => x)
    readonly property string to: Extras.opt("backup", "to").trim()
    readonly property alias busy: work.running
    property real at: 0
    property var end: null
    function run() {
        if (busy) return;
        if (!to || !from.length) { Lumen.openSettings("extras", "backup button"); return }
        end = null; at = 0; work.command = [Lumen.home + "/.local/bin/lumen-tools", "backup", to, ...from]; work.running = true; show();
    }
    function show() { Apps.show("backup", { title: "Backing up", text: from.join(", "), icon: "backup", progress: at, seconds: 86400, actions: [{ id: "stop", label: "Stop" }] }, () => { root.end = { stopped: true }; work.running = false }) }
    Process {
        id: work
        stdout: SplitParser { onRead: line => { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.at !== undefined) { root.at = j.at; root.show() } else root.end = j } }
        onExited: {
            const e = root.end ?? { error: "It stopped halfway" }; file.reload(); Apps.hide("backup");
            if (e.stopped) Action.show("backup", "Stopped. What's copied stays"); else if (e.error) Notifs.note({ key: "backup", icon: "backup", title: "The backup didn't work", text: e.error, seconds: 15 }); else Action.show("backup", "Backed up. " + e.say);
        }
    }
    FileView { id: file; path: Lumen.home + "/.config/lumen/backup.json"; printErrors: false; onLoaded: { try { const j = JSON.parse(text()); root.last = typeof j.at === "number" ? j : null } catch (e) {} } }
}
