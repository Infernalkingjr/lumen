import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import ".."

// A download that's finished goes on the island, with the files that are carried there
Scope {
    id: root
    property var known: null         // what was there already, by name
    property var coming: ({})        // name → size, a moment ago
    property var ours: ({})          // url → when it was put there
    readonly property var busy: /\.(part|crdownload|tmp|download|partial|aria2)$/i
    FolderListModel { id: folder; folder: Downloads.url; showDirs: false; sortField: FolderListModel.Time; onStatusChanged: soon.restart(); onCountChanged: soon.restart() }
    Timer { id: soon; interval: 400; onTriggered: root.look() }
    Timer { interval: 1500; repeat: true; running: Object.keys(root.coming).length > 0; onTriggered: root.look() }
    function look() {
        if (folder.status !== FolderListModel.Ready) return;
        const l = {}; for (let i = 0; i < folder.count; i++) l[folder.get(i, "fileName")] = [folder.get(i, "fileSize"), String(folder.get(i, "fileUrl"))];
        const names = Object.keys(l); if (known === null) { known = names; return }
        const next = {};
        for (const n of names) {
            if (known.includes(n) || busy.test(n)) continue;
            if (names.some(m => busy.test(m) && m.startsWith(n))) { next[n] = -1; continue }        // Firefox keeps the place with an empty file
            if (l[n][0] > 0 && coming[n] === l[n][0]) { known = [...known, n]; Shelf.add([l[n][1]]); ours = Object.assign({}, ours, { [l[n][1]]: Date.now() }); Action.show("download_done", n) } else next[n] = l[n][0];
        }
        known = known.filter(n => n in l); coming = next;
    }
    readonly property int stay: Extras.opt("downshow", "stay")
    Timer { interval: 20000; repeat: true; running: root.stay > 0 && Object.keys(root.ours).length > 0; onTriggered: { const n = Object.assign({}, root.ours); for (const u in n) if (!Shelf.files.includes(u)) delete n[u]; else if (Date.now() - n[u] > root.stay * 60000) { Shelf.remove(u); delete n[u] } root.ours = n } }
}
