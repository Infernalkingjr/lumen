import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Covers words in a picture. It finds the ones that look private; a click takes one in or out, and pulling makes a box for a face.
ExtraWindow {
    id: win
    extra: "hidewords"; title: "Cover names in a picture"; implicitWidth: 960; implicitHeight: 720
    readonly property string work: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-cover"
    property string from: ""
    property var pic: null           // { picture, w, h, words }
    property var flips: ({})         // words somebody clicked
    property var own: []             // boxes that were pulled
    property int turns: 0
    property string problem: ""
    property string saved: ""
    function picked(i) { return pic.words[i].on !== (flips[i] === true) }
    readonly property var boxes: !pic ? [] : [...pic.words.filter((w, i) => picked(i)).map(w => { const m = Math.max(2, w.box[3] * 0.18); return [w.box[0] - m, w.box[1] - m, w.box[2] + 2 * m, w.box[3] + 2 * m] }), ...own]
    Asks { id: ask; file: "round5.py"; onSaid: j => { if (j.error) { win.problem = j.error; return } win.problem = ""; if (j.saved) win.saved = j.saved; else { win.flips = ({}); win.own = []; win.saved = ""; win.pic = j; win.turns++ } } }
    function open(path) { if (ask.ask(["words", path, work, Extras.opt("hidewords", "names")])) from = path }
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", work])
    // a part of the screen: this window hides for it
    property bool away: false
    visible: !away
    readonly property string shot: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-cover-shot.png"
    Process { id: snap; command: ["sh", "-c", 'umask 077; sleep 0.4; g=$(slurp) && grim -g "$g" "$1"', "sh", win.shot]; onExited: code => { win.away = false; if (code === 0) { win.open(win.shot); win.from = "~/Pictures/Screenshot.png" } } }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead {
            title: win.pic ? win.boxes.length + (win.boxes.length === 1 ? " thing covered" : " things covered") : "Cover names"; warn: win.problem !== ""
            about: win.problem || (ask.running ? "Reading it. It stays on this computer" : win.saved ? "Saved as " + win.saved.split("/").pop() : win.pic ? "Click a word, or pull a box over a face. Look at all of it before you share it" : "Drop a picture here")
            PillButton { icon: "screenshot_region"; text: "From the screen"; onClicked: { win.away = true; snap.running = true } }
            PillButton { visible: win.boxes.length > 0 && !win.saved; icon: "save"; text: "Save a copy"; primary: true; busy: ask.running; onClicked: ask.ask(["cover", win.work, win.from], JSON.stringify({ boxes: win.boxes })) }
            PillButton { visible: win.saved !== ""; icon: "content_copy"; text: "Copy it"; onClicked: { Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", win.saved]); Action.show("content_copy", "Copied") } }
        }
        FileSpot { Layout.fillWidth: true; about: "A picture, like ~/Pictures/chat.png"; busy: ask.running; onGiven: p => win.open(p) }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            DropHere { visible: !win.pic; icon: "image"; text: "Drop it here" }
            DropArea { anchors.fill: parent; onDropped: d => { const u = d.urls.map(String).find(u => u.startsWith("file://")); if (u) win.open(decodeURIComponent(u.slice(7))) } }
            Item {
                id: sheet
                visible: win.pic !== null; anchors.centerIn: parent
                readonly property real k: win.pic ? Math.min(parent.width / win.pic.w, parent.height / win.pic.h) : 1
                width: (win.pic?.w ?? 1) * k; height: (win.pic?.h ?? 1) * k
                Image { anchors.fill: parent; cache: false; asynchronous: true; mipmap: true; source: win.pic ? "file://" + win.pic.picture + "?" + win.turns : "" }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.CrossCursor; preventStealing: true
                    property point a
                    onPressed: e => { a = Qt.point(e.x, e.y); pull.x = e.x; pull.y = e.y; pull.width = 0; pull.height = 0 }
                    onPositionChanged: e => { pull.x = Math.max(0, Math.min(a.x, e.x)); pull.y = Math.max(0, Math.min(a.y, e.y)); pull.width = Math.min(width, Math.max(a.x, e.x)) - pull.x; pull.height = Math.min(height, Math.max(a.y, e.y)) - pull.y }
                    onReleased: { if (pull.width > 6 && pull.height > 6) { win.own = [...win.own, [pull.x / sheet.k, pull.y / sheet.k, pull.width / sheet.k, pull.height / sheet.k]]; win.saved = "" } pull.width = 0 }
                }
                Repeater {
                    model: win.pic?.words ?? []
                    Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool on: modelData.on !== (win.flips[index] === true)
                        readonly property real m: Math.max(2, modelData.box[3] * 0.18) * sheet.k
                        x: modelData.box[0] * sheet.k - m; y: modelData.box[1] * sheet.k - m; width: modelData.box[2] * sheet.k + 2 * m; height: modelData.box[3] * sheet.k + 2 * m; radius: 3
                        color: on ? Theme.accent : over.containsMouse ? Theme.alpha(Theme.accent, 0.25) : "transparent"; border.width: 1; border.color: Theme.alpha(Theme.accent, on ? 1 : 0.35)
                        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.flips = Object.assign({}, win.flips, { [parent.index]: !win.flips[parent.index] }); win.saved = "" } }
                    }
                }
                Repeater {
                    model: win.own
                    Rectangle {
                        required property var modelData
                        required property int index
                        x: modelData[0] * sheet.k; y: modelData[1] * sheet.k; width: modelData[2] * sheet.k; height: modelData[3] * sheet.k; radius: 3; color: Theme.accent2 ?? Theme.accent
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { const i = parent.index; win.own = win.own.filter((b, k) => k !== i); win.saved = "" } }
                    }
                }
                Rectangle { id: pull; visible: width > 0; color: Theme.alpha(Theme.accent, 0.4); border.width: 1; border.color: Theme.accent }
            }
        }
    }
}
