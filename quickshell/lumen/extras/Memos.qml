import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Voice memos: talk, stop, and it's a file in ~/Music/Voice memos. Nothing goes anywhere else
ColumnLayout {
    id: m
    readonly property string folder: Lumen.home + "/Music/Voice memos"
    readonly property int rate: 24000
    property var list: []            // newest first: { file, name, sec }
    property string file: ""         // being recorded
    property real since: 0
    property int sec: 0
    property string note: ""
    property string plays: ""
    property string sure: ""         // this one is about to be thrown away
    spacing: 7
    function mm(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
    function toggle() {
        if (rec.running) { rec.signal(2); return }
        note = ""; plays = ""; since = Date.now(); sec = 0; file = folder + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss") + ".wav"; rec.running = true;
    }
    function read() { if (!look.running) look.running = true }
    Component.onCompleted: read()
    Process {
        id: rec
        // half an hour at most, in case it's forgotten
        command: ["sh", "-c", 'mkdir -p "$1" && exec timeout -s INT 1800 pw-record --rate "$3" --channels 1 --format s16 "$2"', "sh", m.folder, m.file, String(m.rate)]
        onExited: code => { if (Date.now() - m.since < 900) m.note = "The microphone can't be used"; m.read() }
    }
    Timer { interval: 1000; repeat: true; running: rec.running; onTriggered: m.sec = (Date.now() - m.since) / 1000 }
    Process {
        id: look
        command: ["find", m.folder, "-maxdepth", "1", "-type", "f", "-name", "*.wav", "-size", "+1k", "-printf", "%T@\\t%s\\t%f\\0"]
        stdout: StdioCollector { onStreamFinished: m.list = text.split("\0").filter(l => l).map(l => l.split("\t")).sort((a, b) => b[0] - a[0]).slice(0, 4).map(l => ({ file: m.folder + "/" + l[2], name: l[2].replace(/\.wav$/, ""), at: new Date(l[0] * 1000), sec: Math.max(1, Math.round((l[1] - 44) / m.rate / 2)) })) }
    }
    Process { id: player; command: ["pw-play", m.plays]; onExited: m.plays = "" }
    onPlaysChanged: { player.running = false; if (plays) Qt.callLater(() => player.running = m.plays !== "") }
    Timer { id: calm; interval: 3000; onTriggered: m.sure = "" }
    RowLayout {
        spacing: 12
        Rectangle {
            implicitWidth: 44; implicitHeight: 44; radius: Theme.r(22); color: rec.running ? Theme.red : Theme.alpha(Theme.red, hot.hovered ? 0.28 : 0.18)
            Icon { anchors.centerIn: parent; name: rec.running ? "stop" : "mic"; size: 22; filled: true; color: rec.running ? Theme.accentFg : Theme.red }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: m.toggle() }
        }
        ColumnLayout {
            spacing: 1; Layout.fillWidth: true
            Label { text: rec.running ? m.mm(m.sec) : "Voice memos"; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; font.pixelSize: rec.running ? 18 : 13; Layout.fillWidth: true }
            Label { text: rec.running ? "Listening" : m.note || (m.list.length ? "" : "Click to talk"); visible: text !== ""; color: m.note && !rec.running ? Theme.red : Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
        }
        IconButton { visible: m.list.length > 0 && !rec.running; icon: "folder_open"; implicitWidth: 28; implicitHeight: 28; iconSize: 17; onClicked: Quickshell.execDetached(["xdg-open", m.folder]) }
    }
    Repeater {
        model: m.list
        RowLayout {
            id: r
            required property var modelData
            readonly property bool on: m.plays === modelData.file
            spacing: 8
            HoverHandler { id: over }
            IconButton { icon: r.on ? "stop" : "play_arrow"; filled: true; implicitWidth: 26; implicitHeight: 26; iconSize: 18; onClicked: m.plays = r.on ? "" : r.modelData.file }
            Label { text: m.sure === r.modelData.file ? "Click again to throw it away" : /^\d{4}-\d\d-\d\d \d\d\.\d\d\.\d\d$/.test(r.modelData.name) ? Qt.formatDateTime(r.modelData.at, "ddd d MMM, ") + Theme.time(r.modelData.at) : r.modelData.name; font.pixelSize: 12; color: r.on ? Theme.accent : Theme.text; Layout.fillWidth: true }
            Label { visible: !over.hovered; text: m.mm(r.modelData.sec); color: Theme.subtext; font.pixelSize: 11; font.features: { "tnum": 1 } }
            IconButton {
                visible: over.hovered; icon: "delete"; implicitWidth: 24; implicitHeight: 24; iconSize: 16; iconColor: m.sure === r.modelData.file ? Theme.red : Theme.subtext
                onClicked: { if (m.sure !== r.modelData.file) { m.sure = r.modelData.file; calm.restart(); return } m.sure = ""; if (r.on) m.plays = ""; bin.command = ["gio", "trash", "--", r.modelData.file]; bin.running = true }
            }
        }
    }
    Process { id: bin; onExited: m.read() }
    Component.onDestruction: if (rec.running) rec.signal(2)
}
