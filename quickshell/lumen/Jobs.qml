pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Work on files for the extras, one after the other, by bin/lumen-files. The island shows how far it is and what came of it.
Singleton {
    id: root
    readonly property string tool: Lumen.home + "/.local/bin/lumen-files"
    property var queue: []           // { args, name, icon, done }
    property var now: null
    property string editing: ""      // the video that's open to cut, for extras/ClipEdit.qml
    function run(args, name, icon, done) { queue = [...queue, { args: args, name: name, icon: icon, done: done ?? null }]; step() }
    function stop() { queue = []; if (proc.running) { stopped = true; proc.running = false } }
    property bool stopped: false
    property var result: null
    function step() {
        if (now || !queue.length) return;
        now = queue[0]; queue = queue.slice(1); result = null; stopped = false; show(-1);
        proc.command = [tool, ...now.args]; proc.running = true;
    }
    function show(at) { Apps.show("job", { title: now.name, text: queue.length ? queue.length + " more after this" : "Working on it", icon: now.icon, progress: at, seconds: 86400, actions: [{ id: "stop", label: "Stop" }] }, () => root.stop()) }
    function name(path) { return path.split("/").pop() }
    function folder(path) { Quickshell.execDetached(["xdg-open", path.replace(/\/[^/]*$/, "")]) }
    Process {
        id: proc
        stdout: SplitParser { onRead: line => { let j = null; try { j = JSON.parse(line) } catch (e) { return } if (j.at !== undefined) root.show(j.at); else root.result = j } }
        onExited: {
            const j = root.now, r = root.stopped ? null : root.result ?? { error: "That didn't work" }; root.now = null;
            if (!r) Apps.hide("job");
            else if (r.error) Apps.show("job", { title: j.name + " didn't work", text: r.error, icon: j.icon, tone: "yellow", seconds: 12, actions: [{ id: "ok", label: "OK" }] }, () => Apps.hide("job"));
            else {
                const one = r.made?.length === 1 ? r.made[0] : "";
                Apps.show("job", { title: one ? root.name(one) : (r.made?.length ?? 0) + " files", text: r.say ?? "", icon: "check", tone: "green", seconds: 14, open: true, actions: [{ id: "folder", label: "Folder" }] },
                          a => { Apps.hide("job"); if (a === "folder" || !one) root.folder(r.made[0]); else Qt.openUrlExternally("file://" + one.split("/").map(encodeURIComponent).join("/")) });
            }
            if (r && !r.error && j.done) j.done(r.made ?? []);
            Qt.callLater(root.step);
        }
    }
}
