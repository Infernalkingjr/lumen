import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Which app uses the internet, from what the system says about its connections. That's only TCP: calls and a lot of
// video go another way, and can't be told apart without being root. The total counts those too.
ExtraWindow {
    id: win
    extra: "netapps"; title: "What uses the internet"; implicitWidth: 560; implicitHeight: 520
    property var now: null
    function rate(n) { return n >= 1e6 ? (n / 1e6).toFixed(1) + " MB/s" : n >= 1e3 ? Math.round(n / 1e3) + " kB/s" : n >= 100 ? "under 1 kB/s" : "–" }
    function size(n) { return n >= 1e9 ? (n / 1e9).toFixed(2) + " GB" : n >= 1e6 ? (n / 1e6).toFixed(1) + " MB" : Math.max(1, Math.round(n / 1e3)) + " kB" }
    readonly property real told: now ? now.apps.reduce((a, r) => a + r.down + r.up, 0) : 0
    readonly property real most: now ? Math.max(20000, ...now.apps.map(r => r.down + r.up)) : 1
    Process { running: true; command: [Lumen.home + "/.local/bin/lumen-sys", "net"]; stdout: SplitParser { onRead: line => { try { win.now = JSON.parse(line) } catch (e) {} } } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "What uses the internet"; about: win.now ? "Since you opened this: " + win.size(win.now.all) : "Listening"
            RowLayout { spacing: 4; Icon { name: "arrow_downward"; size: 16; color: Theme.blue } Label { text: win.rate(win.now?.down ?? 0); font.features: { "tnum": 1 } } }
            RowLayout { spacing: 4; Layout.leftMargin: 8; Icon { name: "arrow_upward"; size: 16; color: Theme.green } Label { text: win.rate(win.now?.up ?? 0); font.features: { "tnum": 1 } } }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: win.now?.apps ?? []; objectProp: "name" }
            delegate: Rectangle {
                id: row
                required property var modelData
                width: ListView.view.width; height: 44; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.05)
                Rectangle { height: parent.height; radius: Theme.r(14); color: Theme.alpha(Theme.accent, 0.18); width: (row.modelData.down + row.modelData.up) > 0 ? Math.max(28, parent.width * Math.min(1, (row.modelData.down + row.modelData.up) / win.most)) : 0; Behavior on width { NumberAnimation { duration: Theme.ms(400); easing.type: Easing.OutCubic } } }
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 } spacing: 10
                    Label { text: row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label { text: win.rate(row.modelData.down); Layout.preferredWidth: 84; horizontalAlignment: Text.AlignRight; color: Theme.blue; font.features: { "tnum": 1 } }
                    Label { text: win.rate(row.modelData.up); Layout.preferredWidth: 84; horizontalAlignment: Text.AlignRight; color: Theme.green; font.features: { "tnum": 1 } }
                    Label { text: win.size(row.modelData.all); Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; color: Theme.subtext; font.features: { "tnum": 1 } }
                }
            }
        }
        Label { visible: win.now !== null; text: "Can't be told apart: " + win.rate(Math.max(0, win.now ? win.now.down + win.now.up - win.told : 0)) + ". Calls, some video, and the network's own talk"; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
    }
}
