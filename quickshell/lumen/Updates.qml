pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// New versions of Lumen, through `lumen-update`. It looks once a day and installs only when asked.
Singleton {
    id: root
    readonly property string tool: Lumen.home + "/.local/bin/lumen-update"
    property string version: ""      // what's running
    property string latest: ""
    property var notes: []
    property bool available: false
    property bool local: false       // from a folder on this computer instead of GitHub
    property string problem: ""
    property bool checked: false
    property real at: 0
    readonly property bool checking: look.running
    property bool installing: false

    function check() { if (!look.running && !installing) look.running = true }
    // Lumen is restarted by it, so it runs on its own. If it fails before that, Lumen is still here to say so.
    function install() {
        if (installing || !available) return;
        installing = true; problem = "";
        Quickshell.execDetached([tool, "install", "--quiet"]);
    }

    Process {
        id: look
        command: [root.tool, "check"]
        stdout: StdioCollector { id: out }
        onExited: {
            root.checked = true; root.at = Date.now();
            try {
                const j = JSON.parse(out.text);
                root.version = String(j.version ?? "");
                root.latest = String(j.latest ?? "");
                root.notes = Array.isArray(j.notes) ? j.notes.map(n => String(n).slice(0, 200)).slice(0, 12) : [];
                root.available = j.available === true;
                root.local = j.local === true;
                root.problem = String(j.problem ?? "");
            } catch (e) { root.problem = "The updater didn't answer" }
        }
    }
    FileView {
        path: Lumen.home + "/.cache/lumen/update-failed"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { if (root.installing && text().trim()) { root.problem = text().trim(); root.installing = false } }
    }
    Timer { interval: 20000; running: Prefs.checkUpdates && !root.checked; onTriggered: root.check() }
    // by the clock and not by the interval, so a laptop that sleeps a lot still looks every day
    Timer { interval: 1800000; repeat: true; running: Prefs.checkUpdates; onTriggered: if (Date.now() - root.at > 86400000) root.check() }
}
