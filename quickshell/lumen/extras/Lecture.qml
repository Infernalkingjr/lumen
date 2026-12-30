import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import ".."
import "StudyRules.js" as Rules

// Records a lecture. What you type while it runs gets the time it was typed at, and a click on it later plays from there.
// In Documents/Lectures: the sound, and next to it the notes as plain text. It goes on when the window is closed
Scope {
    id: root
    readonly property string folder: Quickshell.env("HOME") + "/Documents/Lectures"
    readonly property bool on: rec.running
    property string name: ""
    property string path: ""         // of what's being recorded, without the ending
    property real began: 0
    property int seconds: 0
    property var notes: []           // [{ at, text }]
    property bool stopping: false
    function clock(s) { s = Math.floor(s); return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + String(Math.floor(s / 60) % 60).padStart(s >= 3600 ? 2 : 1, "0") + ":" + String(s % 60).padStart(2, "0") }
    function start(n) {
        if (on) return; name = Rules.line(n, 60).replace(/[\/\\:*?"<>|.]/g, " ").trim() || "Lecture"; path = folder + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd HHmm") + " " + name; notes = []; seconds = 0; began = Date.now(); stopping = false;
        rec.command = ["bash", Quickshell.shellDir + "/extras/lecture.sh", path + ".ogg"]; rec.running = true;
    }
    function stop() { if (on) { stopping = true; rec.signal(15) } }
    function note(t) { notes = [...notes, { at: seconds, text: Rules.line(t, 400) }]; txt.path = path + ".txt"; txt.setText(notes.map(n => clock(n.at) + "  " + n.text).join("\n") + "\n") }
    function read(s) { return String(s).split("\n").map(l => /^(?:(\d+):)?(\d{1,2}):(\d\d)  (.*)$/.exec(l)).filter(m => m).map(m => ({ at: (m[1] || 0) * 3600 + m[2] * 60 + +m[3], text: m[4] })) }
    Connections { target: Extras; function onAct(id, what) { if (id !== "lecture") return; if (what === "rec") { if (root.on) root.stop(); else { root.start(Classes.at.now?.name ?? ""); Extras.open("lecture") } } else Extras.open("lecture") } }
    FileView { id: txt; printErrors: false; preload: false }
    Process {
        id: rec
        onRunningChanged: Extras.dot("lecture", running ? { icon: "mic", tone: "red", what: "show" } : null)
        onExited: code => { if (code && !root.stopping) School.tell({ key: "lecture", app: "Lecture", icon: "mic_off", title: "The recording stopped", text: root.seconds > 3 ? "What it had is in Documents/Lectures" : "Is there a microphone?" }); else School.tell({ key: "lecture", app: "Lecture", icon: "mic", title: root.name + " is saved", text: root.clock(root.seconds) + ", in Documents/Lectures", button: "Open", run: () => Extras.open("lecture") }) }
    }
    Timer { interval: 1000; repeat: true; running: root.on; onTriggered: root.seconds = Math.floor((Date.now() - root.began) / 1000) }
    Component.onDestruction: { Extras.dot("lecture", null); if (rec.running) rec.signal(15) }
    LazyLoader {
        active: Extras.windows.includes("lecture")
        ExtraWindow {
            id: win
            extra: "lecture"; title: "Lectures"; implicitWidth: 500; implicitHeight: 600
            property string open: ""        // an old one, its path without the ending
            property var old: []            // its notes
            onOpenChanged: { player.stop(); old = []; oldText.path = open ? open + ".txt" : "" }
            FileView { id: oldText; printErrors: false; onLoaded: win.old = root.read(text()); onLoadFailed: win.old = [] }
            MediaPlayer { id: player; source: win.open ? Qt.url("file://" + win.open.split("/").map(encodeURIComponent).join("/") + ".ogg") : ""; audioOutput: AudioOutput {} }
            function title(n) { const m = /^(\d{4}-\d\d-\d\d) (\d\d)(\d\d) (.*)$/.exec(n); return m ? { name: m[4], when: Qt.formatDate(Rules.date(m[1]), "ddd d MMM") + ", " + Theme.time(new Date(2000, 0, 1, m[2], m[3])) } : { name: n, when: "" } }
            component Notes: ListView {
                id: nl
                property var list
                property bool goes: false
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds; model: list
                onCountChanged: if (!goes) positionViewAtEnd()
                delegate: Rectangle {
                    id: nr
                    required property var modelData
                    width: ListView.view.width; height: words.implicitHeight + 16; radius: Theme.r(11); color: nl.goes && nm.containsMouse ? Theme.alpha(Theme.text, 0.07) : "transparent"
                    Label { x: 10; y: 8; text: root.clock(nr.modelData.at); color: Theme.accent; font.features: { "tnum": 1 }; font.weight: Font.DemiBold; font.pixelSize: Theme.px(12) }
                    Label { id: words; x: 76; y: 7; width: parent.width - 86; wrapMode: Text.Wrap; text: nr.modelData.text || "Marked"; color: nr.modelData.text ? Theme.text : Theme.muted }
                    MouseArea { id: nm; anchors.fill: parent; enabled: nl.goes; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { player.play(); player.position = Math.max(0, nr.modelData.at - 3) * 1000 } }
                }
            }
            // ---------- recording ----------
            ColumnLayout {
                anchors.fill: parent; visible: root.on; spacing: 12
                RowLayout {
                    spacing: 12
                    Rectangle { implicitWidth: 12; implicitHeight: 12; radius: 6; color: Theme.red }
                    ColumnLayout { spacing: 0; Layout.fillWidth: true; Label { text: root.clock(root.seconds); font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold; font.features: { "tnum": 1 } } Label { text: root.name; color: Theme.subtext; Layout.fillWidth: true } }
                    PillButton { implicitHeight: 40; icon: "bookmark"; text: "Mark"; onClicked: root.note("") }
                    PillButton { implicitHeight: 40; icon: "stop"; text: "Stop"; danger: true; onClicked: root.stop() }
                }
                Notes { list: root.notes; Label { anchors.centerIn: parent; visible: !root.notes.length; text: "Type a note and it remembers when.\nLater a click on it plays from there."; horizontalAlignment: Text.AlignHCenter; color: Theme.muted } }
                Entry { Layout.fillWidth: true; implicitHeight: 44; size: 14; most: 400; hint: "A note, then Enter"; onVisibleChanged: if (visible) input.forceActiveFocus(); onEnter: t => { if (t.trim()) root.note(t); text = "" } }
            }
            // ---------- an old one ----------
            ColumnLayout {
                anchors.fill: parent; visible: !root.on && win.open !== ""; spacing: 12
                RowLayout { spacing: 8; IconButton { icon: "arrow_back"; onClicked: win.open = "" } ColumnLayout { spacing: 0; Layout.fillWidth: true; readonly property var t: win.title(win.open.split("/").pop()); Label { text: parent.t.name; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true } Label { text: parent.t.when; color: Theme.subtext; font.pixelSize: Theme.px(12) } } }
                RowLayout {
                    spacing: 8
                    IconButton { implicitWidth: 38; implicitHeight: 38; active: true; filled: true; icon: player.playbackState === MediaPlayer.PlayingState ? "pause" : "play_arrow"; onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play() }
                    Slider { Layout.fillWidth: true; icon: "graphic_eq"; value: player.duration > 0 ? player.position / player.duration : 0; text: root.clock(player.position / 1000) + " of " + root.clock(player.duration / 1000); onMoved: v => player.position = v * player.duration }
                }
                Notes { goes: true; list: win.old; Label { anchors.centerIn: parent; visible: !win.old.length; text: "No notes in this one"; color: Theme.muted } }
            }
            // ---------- all of them ----------
            ColumnLayout {
                anchors.fill: parent; visible: !root.on && win.open === ""; spacing: 12
                ToolHead { title: "Lectures"; about: "Ask before you record somebody" }
                RowLayout { spacing: 8; Entry { id: what; Layout.fillWidth: true; implicitHeight: 42; most: 60; text: Classes.at.now?.name ?? ""; hint: "What is it?"; onEnter: t => root.start(t) } PillButton { implicitHeight: 42; icon: "mic"; text: "Record"; primary: true; onClicked: root.start(what.text) } }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5; boundsBehavior: Flickable.StopAtBounds
                    model: FolderListModel { id: files; folder: "file://" + root.folder; nameFilters: ["*.ogg"]; showDirs: false; sortField: FolderListModel.Name; sortReversed: true }
                    Label { anchors.centerIn: parent; visible: files.count === 0; text: "Nothing recorded yet"; color: Theme.muted }
                    delegate: Rectangle {
                        id: o
                        required property string fileBaseName
                        readonly property var t: win.title(fileBaseName)
                        width: ListView.view.width; height: 50; radius: Theme.r(14); color: Theme.alpha(Theme.text, om.containsMouse ? 0.09 : 0.05)
                        ColumnLayout { anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 0; Label { text: o.t.name; font.weight: Font.DemiBold; Layout.fillWidth: true } Label { text: o.t.when; color: Theme.subtext; font.pixelSize: Theme.px(11) } }
                        MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.open = root.folder + "/" + o.fileBaseName }
                    }
                }
                PillButton { visible: files.count > 0; implicitHeight: 28; icon: "folder"; text: "The files"; onClicked: Quickshell.execDetached(["xdg-open", root.folder]) }
            }
        }
    }
}
