import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Colours another program with extras/dye.py for as long as the extra `extra` is on, and gives it back when it's switched off.
// Not when Lumen stops: then it stays the way it is
Scope {
    id: d
    property string extra
    property string what
    property var more: []
    readonly property var cmd: ["timeout", "60", "python3", "-I", Quickshell.shellPath("extras/dye.py")]
    property bool again: false
    function go() { if (work.running) again = true; else { again = false; work.running = true } }
    onMoreChanged: soon.restart()
    Component.onCompleted: soon.restart()
    Component.onDestruction: if (Extras.loaded && !Extras.on(extra)) Quickshell.execDetached(["sh", "-c", 'o=$("$@") && n=$(printf %s "$o" | jq -r ".notes[]?") && [ -n "$n" ] && notify-send -a Lumen "Your settings are back" "$n"', "sh", ...cmd, "off", what])
    Timer { id: soon; interval: 700; onTriggered: d.go() }       // a theme comes in a few files, and a press on another look can be followed by one more
    FileView { path: Lumen.home + "/.config/lumen/current-theme.json"; watchChanges: true; printErrors: false; onFileChanged: { reload(); soon.restart() } }
    Process {
        id: work
        command: [...d.cmd, "on", d.what, ...d.more]
        stdout: StdioCollector { id: out }
        onExited: {
            let j = {}; try { j = JSON.parse(out.text) } catch (e) {}
            // only while they're looking at the switch: not each time Lumen starts
            const l = Object.keys(j.left ?? {}).map(k => k + ": " + j.left[k]);
            if (Lumen.settingsOpen && (j.error || l.length || !j.did?.length)) Quickshell.execDetached(["notify-send", "-a", "Lumen", "--", Extras.get(d.extra).name, j.error || l.join("\n") || "None of these programs has settings here"]);
            if (d.again) d.go();
        }
    }
}
