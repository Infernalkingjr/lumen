import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// How many updates there are. A click lists them, and only a terminal you can see installs them
BarBit {
    id: b
    property var list: []
    property string problem: ""
    property real at: 0
    property bool open: false
    icon: "system_update_alt"; tint: list.some(u => u.restart) ? Theme.yellow : Theme.accent; taps: true
    shown: list.length > 0; text: String(list.length)
    onTapped: open = true
    Asks { id: ask; onSaid: j => { b.problem = j.error ?? ""; b.at = Date.now(); if (j.list) b.list = j.list } }
    Timer { interval: 60000; repeat: true; running: !Sys.locked && b.piece?.live !== false; onTriggered: if (Date.now() - b.at > (b.problem ? 0.5 : 3) * 3600000 && !Game.on && !LowPower.on) ask.ask(["updates"]) }
    Timer { interval: 3000; running: true; onTriggered: ask.ask(["updates"]) }
    LazyLoader {
        active: b.open
        ExtraWindow {
            id: win
            title: "Updates"; implicitWidth: 620; implicitHeight: 560
            onClosed: b.open = false
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: b.open = false
                ToolHead {
                    title: b.list.length + (b.list.length === 1 ? " update" : " updates"); warn: b.problem !== ""
                    about: b.problem || (b.list.some(u => u.restart) ? "Restart after this one" : "The big steps come first")
                    PillButton { icon: "refresh"; busy: ask.running; onClicked: ask.ask(["updates"]) }
                    // the system's own way of updating, in a terminal: it asks for the password itself
                    PillButton { icon: "terminal"; text: "Update"; primary: true; visible: b.list.length > 0; onClicked: { b.open = false; Quickshell.execDetached(["foot", "-e", "sh", "-c", '"$HOME/.local/bin/lumen" sysupdate; printf "\\nEnter closes this "; read -r _']) } }
                }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; model: b.list; boundsBehavior: Flickable.StopAtBounds
                    delegate: Item {
                        id: row
                        required property var modelData
                        width: ListView.view.width; height: 36
                        RowLayout {
                            anchors { fill: parent; leftMargin: 4; rightMargin: 8 } spacing: 10
                            Icon { name: row.modelData.restart ? "restart_alt" : row.modelData.big ? "new_releases" : "arrow_upward"; size: 17; color: row.modelData.restart ? Theme.yellow : row.modelData.big ? Theme.accent : Theme.muted }
                            Label { text: row.modelData.name; Layout.fillWidth: true }
                            Label { text: row.modelData.was + "  to  " + row.modelData.is; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.maximumWidth: 300 }
                        }
                    }
                }
            }
        }
    }
}
