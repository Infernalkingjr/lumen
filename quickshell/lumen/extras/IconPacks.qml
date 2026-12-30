import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// The icon packs on this computer, each with ten of its own icons. A click puts it on
ExtraWindow {
    id: w
    extra: "iconpacks"; title: "Icon packs"; implicitWidth: 660; implicitHeight: 560
    property var packs: []
    property string now: ""
    property bool changed: false
    property bool failed: false
    readonly property var cmd: ["timeout", "60", "python3", "-I", Quickshell.shellPath("extras/dye.py")]
    function run(a) { if (!proc.running) { proc.command = [...cmd, ...a]; proc.running = true } }
    Component.onCompleted: run(["icons", "list"])
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => { try { const j = JSON.parse(out.text); if (j.packs) { w.packs = j.packs; w.now = j.now; w.changed = j.changed; w.failed = false } else if (j.did) Qt.callLater(() => w.run(["icons", "list"])); else w.failed = true } catch (e) { w.failed = true } }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        RowLayout {
            ColumnLayout {
                spacing: 2; Layout.fillWidth: true
                Label { text: "Icon packs"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
                Label { text: w.failed ? "They couldn't be read" : "For your apps and files. Some apps only see it after a restart"; color: w.failed ? Theme.red : Theme.subtext; font.pixelSize: Theme.px(12) }
            }
            PillButton { visible: w.changed; icon: "undo"; text: "The one from before"; onClicked: w.run(["off", "icons"]) }
        }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 8; model: w.packs; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool sel: w.now === modelData.id
                width: ListView.view.width; height: 92; radius: Theme.r(18); color: hov.hovered || sel ? Theme.surface2 : Theme.surface; border.width: sel ? 2 : 0; border.color: Theme.accent
                Label { x: 16; y: 11; width: parent.width - 60; text: row.modelData.name; font.weight: Font.DemiBold; font.pixelSize: Theme.px(13) }
                Icon { visible: row.sel; anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 9 } name: "check"; size: 18; color: Theme.accent }
                Row {
                    x: 16; y: 37; spacing: 17
                    Repeater { model: row.modelData.icons; Image { required property string modelData; width: 42; height: 42; sourceSize: Qt.size(84, 84); asynchronous: true; fillMode: Image.PreserveAspectFit; source: "file://" + modelData.split("/").map(encodeURIComponent).join("/") } }
                }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: if (!row.sel) w.run(["icons", "set", row.modelData.id]) }
            }
        }
    }
}
