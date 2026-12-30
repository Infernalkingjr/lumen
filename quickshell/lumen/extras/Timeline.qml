import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// The windows of a day: a line of colour for when, and a list to go back to one
Scope {
    readonly property bool on: WinLog.wanted       // it starts to write down once somebody asks for it
    Connections { target: Extras; function onAct(id, what) { if (id === "timeline" && what === "forget") { WinLog.forget(); Action.show("delete_sweep", "Forgotten") } } }
    LazyLoader {
        active: Extras.windows.includes("timeline")
        ExtraWindow {
            id: win
            extra: "timeline"; title: "What was open"; implicitWidth: 720; implicitHeight: 600
            property int back: 0
            property string only: ""
            readonly property date day: { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate() - back) }
            readonly property var list: WinLog.list.filter(e => e.at >= day.getTime() && e.at < day.getTime() + Rules.DAY)
            readonly property var apps: { const c = {}; for (const e of list) c[e.a] = (c[e.a] || 0) + e.s; return Object.keys(c).sort((a, b) => c[b] - c[a]).map(a => ({ a: a, s: c[a] })) }
            readonly property var inks: [Theme.accent, Theme.green, Theme.yellow, Theme.magenta, Theme.cyan, Theme.red]
            function ink(a) { const i = apps.findIndex(x => x.a === a); return i < 6 ? inks[i] : Theme.muted }
            readonly property real first: list.length ? Math.floor(list[0].at / 3600000) * 3600000 : 0
            readonly property real last: list.length ? Math.max(first + 3600000, Math.ceil((list[list.length - 1].at + list[list.length - 1].s * 1000) / 3600000) * 3600000) : 1
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead {
                    title: win.back === 0 ? "Today" : win.back === 1 ? "Yesterday" : Qt.formatDate(win.day, "dddd d MMMM"); about: win.list.length ? Rules.long(win.apps.reduce((n, x) => n + x.s, 0)) + " in " + win.apps.length + (win.apps.length === 1 ? " app" : " apps") : "Nothing was open that it knows of"
                    IconButton { icon: "chevron_left"; enabled: win.back < 13; opacity: enabled ? 1 : 0.3; onClicked: { win.only = ""; win.back++ } }
                    IconButton { icon: "chevron_right"; enabled: win.back > 0; opacity: enabled ? 1 : 0.3; onClicked: { win.only = ""; win.back-- } }
                }
                Item {
                    id: lane
                    visible: win.list.length > 0; Layout.fillWidth: true; implicitHeight: 52
                    Rectangle { width: parent.width; height: 32; radius: Theme.r(10); color: Theme.alpha(Theme.text, 0.06) }
                    Repeater {
                        model: win.list
                        Rectangle {
                            required property var modelData
                            x: (modelData.at - win.first) / (win.last - win.first) * lane.width; width: Math.max(1.5, modelData.s * 1000 / (win.last - win.first) * lane.width); height: 32; radius: Math.min(3, width / 2)
                            color: win.ink(modelData.a); opacity: win.only && win.only !== modelData.a ? 0.15 : 1
                        }
                    }
                    Repeater {
                        model: { const h = Math.round((win.last - win.first) / 3600000), step = Math.max(1, Math.ceil(h / 8)), l = []; for (let i = 0; i <= h; i += step) l.push(win.first + i * 3600000); return l }
                        Label { required property real modelData; y: 35; x: Math.min(lane.width - width, (modelData - win.first) / (win.last - win.first) * lane.width); text: Theme.time(new Date(modelData)); color: Theme.muted; font.pixelSize: Theme.px(10) }
                    }
                }
                Flow {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: win.apps.slice(0, 6)
                        Rectangle {
                            id: chip
                            required property var modelData
                            width: cr.width + 22; height: 28; radius: Theme.r(14); color: Theme.alpha(Theme.text, win.only === modelData.a ? 0.18 : 0.07)
                            Row { id: cr; anchors.centerIn: parent; spacing: 7
                                Rectangle { width: 9; height: 9; radius: 4.5; color: win.ink(chip.modelData.a); anchors.verticalCenter: parent.verticalCenter }
                                Label { text: WinLog.name(chip.modelData.a) + "  " + Rules.long(chip.modelData.s); font.pixelSize: Theme.px(12) } }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.only = win.only === chip.modelData.a ? "" : chip.modelData.a }
                        }
                    }
                }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                    model: win.list.filter(e => !win.only || e.a === win.only).reverse()
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        width: ListView.view.width; height: 40; radius: Theme.r(12); color: Theme.alpha(Theme.text, over.containsMouse ? 0.08 : 0)
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 12 } spacing: 12
                            Label { text: Theme.time(new Date(row.modelData.at)); color: Theme.subtext; font.features: { "tnum": 1 } Layout.preferredWidth: 62 }
                            Rectangle { implicitWidth: 4; implicitHeight: 22; radius: 2; color: win.ink(row.modelData.a) }
                            Label { text: row.modelData.t || WinLog.name(row.modelData.a); Layout.fillWidth: true }
                            Label { text: Rules.long(row.modelData.s); color: Theme.subtext; font.pixelSize: Theme.px(12) }
                        }
                        MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Extras.shut("timeline"); WinLog.go(row.modelData) } }
                    }
                }
                Label { text: "Click one to go back to it. Kept on this computer for two weeks, without private windows"; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            }
        }
    }
}
