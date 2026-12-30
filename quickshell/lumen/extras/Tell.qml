import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Waits for a command that runs in a terminal, or for a website that's down, and says so. The launcher starts it ("done", "back …")
Scope {
    id: root
    property var list: []
    onListChanged: { LaunchMore.waits = list; Extras.dot("tellme", list.length ? { icon: "hourglass_top", tone: "yellow", what: list.some(w => w.kind === "job") ? "job" : "site" } : null) }
    Component.onDestruction: { LaunchMore.waits = []; Extras.dot("tellme", null) }
    Connections {
        target: LaunchMore
        function onWait(w) { if (!root.list.some(x => x.id === w.id) && root.list.length < 20) { root.list = [...root.list, Object.assign({ since: Date.now() }, w)]; Action.show("hourglass_top", w.kind === "job" ? "I'll tell you when it's done" : "Looking at " + w.name) } }
        function onUnwait(id) { root.list = root.list.filter(w => w.id !== id) }
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "tellme") Lumen.openLauncher(what === "site" ? "back " : "done ") } }
    function end(w, title, text, icon) { list = list.filter(x => x.id !== w.id); Notifs.note({ app: "Lumen", icon: icon, title: title, text: text }) }
    Instantiator {
        model: ScriptModel { values: root.list.filter(w => w.kind === "job"); objectProp: "id" }
        delegate: Process { required property var modelData; running: true; command: [LaunchMore.tool, "wait", String(modelData.pid), String(modelData.start)]
                            onExited: code => { if (code === 0) root.end(modelData, "It's done", modelData.name + "\nYou waited " + LaunchMore.span(Math.max(1, Math.round((Date.now() - modelData.since) / 1000))), "task_alt"); else root.list = root.list.filter(w => w.id !== modelData.id) } }
    }
    Instantiator {
        model: ScriptModel { values: root.list.filter(w => w.kind === "site"); objectProp: "id" }
        delegate: Scope {
            id: one
            required property var modelData
            property bool down: false        // it was, since we look
            Timer { interval: 60000; repeat: true; running: true; triggeredOnStart: true; onTriggered: if (Date.now() - one.modelData.since > 86400000) root.end(one.modelData, one.modelData.name + " didn't come back", "A day is over, so nobody asks any more", "language"); else ask.running = true }
            Process {
                id: ask
                command: [LaunchMore.tool, "site", one.modelData.url]
                stdout: StdioCollector { id: said }
                onExited: {
                    let j = null; try { j = JSON.parse(said.text) } catch (e) {}
                    if (j?.error) root.end(one.modelData, "Can't look at " + one.modelData.name, j.error, "language");
                    else if (j?.up) root.end(one.modelData, one.modelData.name + (one.down ? " is back" : " is up"), one.down ? "It was gone for " + LaunchMore.span(Math.round((Date.now() - one.modelData.since) / 1000)) + " or longer" : "It answers, so there's nothing to wait for", "language");
                    else one.down = true;
                }
            }
        }
    }
}
