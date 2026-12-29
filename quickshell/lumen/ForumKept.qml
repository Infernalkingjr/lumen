import QtQuick
import Quickshell.Io

// The few things these extras remember: the day and week they last said something. ~/.config/lumen/together.json
FileView {
    id: k
    property var saved: null             // null until it's read
    path: Lumen.home + "/.config/lumen/together.json"
    printErrors: false; blockLoading: true; watchChanges: true
    onFileChanged: reload()
    onLoadFailed: saved = {}
    onLoaded: { try { const j = JSON.parse(text()); saved = j && typeof j === "object" ? j : {} } catch (e) { saved = {} } }
    function put(o) { saved = Object.assign({}, saved, o); setText(JSON.stringify(saved) + "\n") }
}
