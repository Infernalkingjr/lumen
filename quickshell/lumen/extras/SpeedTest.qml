import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

// How fast the internet is, measured with Cloudflare's public test. Nothing runs until Start is pressed.
ExtraWindow {
    id: win
    extra: "speedtest"; title: "Speed test"; implicitWidth: 460; implicitHeight: 400
    property string phase: ""        // "" | wait | down | up | done
    property real down: 0
    property real up: 0
    property int trip: 0
    property real at: 0
    property string problem: ""
    function start() { down = 0; up = 0; trip = 0; at = 0; problem = ""; phase = "wait"; proc.running = true }
    function big(n) { return n >= 1e9 ? (n / 1e9).toFixed(2) : n >= 1e8 ? Math.round(n / 1e6) : (n / 1e6).toFixed(1) }
    function unit(n) { return n >= 1e9 ? "Gbit/s" : "Mbit/s" }
    Process {
        id: proc
        command: [Lumen.home + "/.local/bin/lumen-sys", "speed"]
        stdout: SplitParser { onRead: line => {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.error) win.problem = j.error; else if (j.wait !== undefined) { win.trip = Math.max(1, j.wait); win.phase = "down" }
            else { const k = j.down !== undefined ? "down" : "up"; win.phase = k; win[k] = j[k]; win.at = j.at ?? 1 }
        } }
        onExited: win.phase = win.problem ? "" : "done"
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        ToolHead { title: "Speed test"; warn: win.problem !== ""; about: win.problem || (win.phase === "" ? "About 12 seconds, and up to a few hundred MB on fast internet" : win.phase === "done" ? "Done. Asks speed.cloudflare.com" : win.phase === "wait" ? "Connecting" : win.phase === "down" ? "Downloading" : "Uploading") }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            Ring { anchors.centerIn: parent; size: 190; line: 10; value: win.phase === "done" ? 1 : win.phase === "down" || win.phase === "up" ? win.at : 0; color: win.phase === "up" ? Theme.green : Theme.accent }
            Column {
                anchors.centerIn: parent
                readonly property real n: win.phase === "up" ? win.up : win.down
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.phase === "" || win.phase === "wait" ? "–" : win.big(parent.n); font.family: Theme.big; font.pixelSize: Theme.bigPx(46); font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: (win.phase === "up" ? "up, " : "down, ") + win.unit(parent.n); color: Theme.subtext }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            component Num: ColumnLayout { property string name; property string text; spacing: 0; Layout.preferredWidth: 90; Label { text: parent.name; color: Theme.subtext; font.pixelSize: Theme.px(11) } Label { text: parent.text; font.weight: Font.DemiBold } }
            Num { name: "Down"; text: win.down ? win.big(win.down) + " " + win.unit(win.down) : "–" }
            Num { name: "Up"; text: win.up ? win.big(win.up) + " " + win.unit(win.up) : "–" }
            Num { name: "There and back"; text: win.trip ? win.trip + " ms" : "–" }
            Item { Layout.fillWidth: true }
            PillButton { text: proc.running ? "Stop" : win.phase === "done" ? "Again" : "Start"; primary: !proc.running; onClicked: if (proc.running) { proc.running = false; win.problem = "Stopped" } else win.start() }
        }
    }
}
