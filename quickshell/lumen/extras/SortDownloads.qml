import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import ".."

// New downloads go into folders by kind. What was there when it was turned on stays, unless someone asks. See bin/lumen-files.
Scope {
    id: root
    Component.onDestruction: if (!Extras.on("downsort")) Quickshell.execDetached([Jobs.tool, "sort-off"])
    Connections { target: Extras; function onAct(id, what) { if (id === "downsort") root.ask(what === "undo" ? ["unsort"] : ["sort", "now"]) } }
    property var next: []
    function ask(args) { next = [...next.filter(n => n.join() !== args.join()), args]; step() }
    function step() { if (proc.running || !next.length) return; proc.command = [Jobs.tool, ...next[0]]; next = next.slice(1); proc.running = true }
    Process {
        id: proc
        stdout: StdioCollector { id: said }
        onExited: {
            let j = {}; try { j = JSON.parse(said.text) } catch (e) {}
            const m = j.moved ?? [], back = command[1] === "unsort";
            for (const x of m) Shelf.moved(x[0], x[1]);
            if (m.length && back) Action.show("undo", m.length + (m.length === 1 ? " file" : " files") + " back in Downloads");
            else if (m.length) Apps.show("sorted", { title: m.length === 1 ? Jobs.name(m[0][1]) : m.length + " downloads sorted", text: [...new Set(m.map(x => x[1].split("/").slice(-2)[0]))].map(k => "into " + k).join(", "), icon: "drive_file_move", seconds: 30, open: true, actions: [{ id: "undo", label: "Undo" }] },
                                         a => { Apps.hide("sorted"); if (a === "undo") root.ask(["unsort"]); else Jobs.folder(m[0][1]) });
            else if (j.failed && (back || command[2] === "now")) Action.show("error", j.failed + " couldn't be moved");
            else if (command[2] === "now") Action.show("drive_file_move", "Nothing to sort");
            else if (back) Action.show("undo", "Nothing to undo");
            if (j.wait > 0) later.restart();
            Qt.callLater(root.step);
        }
    }
    FolderListModel { id: folder; folder: Downloads.url; showDirs: false; onCountChanged: soon.restart() }
    Timer { id: soon; interval: 1500; running: true; onTriggered: root.ask(["sort"]) }
    Timer { id: later; interval: 40000; onTriggered: root.ask(["sort"]) }
}
