import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Looks at a part of the screen every few seconds and says so when it changes. The pictures stay in memory and go nowhere
Scope {
    id: root
    property bool on: false
    property bool stopped: false
    function stop() { stopped = true; eye.running = false; on = false; Extras.dot("watchpart", null) }
    Connections { target: Extras; function onAct(id, what) { if (id !== "watchpart") return; if (root.on || eye.running) { root.stop(); Action.show("visibility_off", "Stopped watching") } else if (!pick.running) pick.running = true } }
    Process { id: pick; command: ["slurp", "-f", "%x,%y %wx%h"]; stdout: StdioCollector { id: area } onExited: code => { const g = area.text.trim(); if (code === 0 && g) { root.stopped = false; eye.command = ["python3", "-I", Quickshell.shellPath("extras/round3.py"), "watch", g, String(Extras.opt("watchpart", "much"))]; eye.running = true } } }
    Process {
        id: eye
        stdout: SplitParser {
            onRead: line => {
                let j = null; try { j = JSON.parse(line) } catch (e) { return }
                if (j.on) { root.on = true; Extras.dot("watchpart", { icon: "visibility", tone: Theme.accent, what: "pick" }); Action.show("visibility", "Watching that part") }
                else if (j.changed) Notifs.note({ key: "watchpart", icon: "visibility", title: "It changed", text: "The part of the screen you're watching looks different now", seconds: 30, actions: [{ label: "Watch it again", run: () => { root.stopped = false; eye.running = true } }] });
                else if (j.error) Action.show("visibility_off", j.error);
            }
        }
        onExited: { root.on = false; Extras.dot("watchpart", null) }
    }
    Component.onDestruction: Extras.dot("watchpart", null)
}
