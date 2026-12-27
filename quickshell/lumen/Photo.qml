pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The photo widget's picture: one file, or a folder that moves on every 10 minutes.
// Only files that `lumen-do picture` calls real pictures of a sane size are opened.
Singleton {
    id: w
    readonly property string path: Desktop.photo
    property var files: []
    property int at: 0
    property string shown: ""        // checked, and safe to open
    property bool looked: false
    property int tries: 0
    readonly property string source: shown ? "file://" + shown.split("/").map(encodeURIComponent).join("/") : ""
    readonly property string note: !path ? "No picture chosen" : looked && !shown ? "No picture there that can be shown" : ""
    readonly property bool many: files.length > 1
    readonly property bool active: path !== "" && Desktop.on && Desktop.isOn("photo")

    function next() { if (files.length) { at = (at + 1) % files.length; look() } }
    function look() { if (files.length && !check.running) { check.file = files[at]; check.running = true } else if (!files.length) looked = true }
    // after everything that hangs off the path has been worked out, or it lists the old one
    function read() { looked = false; tries = 0; files = []; shown = ""; Qt.callLater(start) }
    function start() { list.running = false; if (active) { list.command = find(path); list.running = true } }
    function find(p) { return ["find", "-L", p, "-maxdepth", "1", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-print0"] }
    onPathChanged: read()
    onActiveChanged: read()
    Component.onCompleted: read()
    Process {
        id: list
        stdout: StdioCollector { onStreamFinished: {
            const f = text.split("\0").filter(x => x).sort().slice(0, 2000);
            w.files = f; w.at = f.length ? Math.floor(Math.random() * f.length) : 0; w.look();
        } }
    }
    Process {
        id: check
        property string file
        command: ["timeout", "5", Lumen.home + "/.local/bin/lumen-do", "picture", file]
        onExited: code => {
            if (!w.files.includes(file)) { w.look(); return }   // another folder was chosen meanwhile
            if (code === 0) { w.shown = file; w.looked = true; w.tries = 0 }
            else if (++w.tries < Math.min(20, w.files.length)) Qt.callLater(w.next);
            else { w.shown = ""; w.looked = true; w.tries = 0 }
        }
    }
    Timer { interval: 600000; repeat: true; running: w.active && w.many && !Desktop.covered; onTriggered: w.next() }

    // the file picker, from Studio
    function choose(folder) {
        Lumen.close();
        picker.command = ["zenity", "--file-selection", "--title=Picture for the desktop"].concat(folder ? ["--directory"] : ["--file-filter=Pictures | *.jpg *.jpeg *.png *.webp *.JPG *.PNG"]);
        picker.running = true;
    }
    Process { id: picker; stdout: StdioCollector { id: picked } onExited: code => { const p = picked.text.replace(/\n$/, ""); if (code === 0 && p.startsWith("/")) Desktop.setPhoto(p) } }
}
