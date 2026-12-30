import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

// A Minecraft server, the way the game's own list asks it: is it up, who's on, how fast. Only the address that's typed in is asked
ColumnLayout {
    id: s
    readonly property string server: Rules.host(Extras.opt("servercard", "server"))
    property var got: null
    property bool down: false
    property var past: []            // how many were on, a number a minute while it can be seen
    readonly property bool live: !Desktop.covered && !Sys.locked && server !== ""
    spacing: 8
    onServerChanged: { got = null; down = false; past = []; proc.running = false; soon.restart() }
    Timer { id: soon; interval: 200; onTriggered: if (s.live && !proc.running) proc.running = true }
    Timer { interval: LowPower.on ? 180000 : 60000; repeat: true; triggeredOnStart: true; running: s.live; onTriggered: if (!proc.running) proc.running = true }
    Process {
        id: proc
        command: ["timeout", "10", "python3", "-I", Quickshell.shellPath("extras/players.py"), s.server, "all"]
        stdout: StdioCollector { id: out }
        onExited: code => { if (code === 143 || code === 15) return; try { if (code !== 0) throw 0; s.got = JSON.parse(out.text); s.down = false; s.past = [...s.past, s.got.online].slice(-48) } catch (e) { s.down = true } }
    }
    RowLayout {
        WidgetTitle { icon: "dns"; text: Extras.opt("servercard", "name").trim() || s.server || "Minecraft server"; Layout.fillWidth: true }
        Rectangle { visible: s.down || s.got !== null; implicitWidth: 8; implicitHeight: 8; radius: 4; color: s.down ? Theme.red : Theme.green }
        Label { text: s.down ? "No answer" : s.got ? s.got.ms + " ms" : ""; color: Theme.subtext; font.pixelSize: 11 }
    }
    Label { visible: !s.server; text: "Type its address in Settings, Extras, Widgets"; color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap; Layout.fillWidth: true }
    RowLayout {
        visible: s.got !== null; opacity: s.down ? 0.45 : 1
        Label { text: s.got ? s.got.online : ""; font.pixelSize: 26; font.weight: Font.Bold; font.family: Theme.big }
        Label { text: s.got ? "of " + s.got.max + " playing" : ""; color: Theme.subtext; font.pixelSize: 12; Layout.fillWidth: true; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 5 }
        Row {
            visible: s.past.length > 1; spacing: 2; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 6
            readonly property real peak: Math.max(1, ...s.past)
            Repeater { model: s.past.slice(-20); Rectangle { required property real modelData; anchors.bottom: parent.bottom; width: 3; height: 3 + 19 * modelData / parent.peak; radius: 1.5; color: Theme.accent } }
        }
    }
    Label { visible: text !== ""; opacity: s.down ? 0.45 : 1; text: (s.got?.names ?? []).join(", "); wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
    Label { visible: text !== ""; text: [s.got?.words, s.got?.version].filter(x => x).join(" · "); color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
}
