import QtQuick
import QtQuick.Layouts
import ".."

// How the computer is doing, in plain words. It only looks: nothing is changed
ExtraWindow {
    id: win
    extra: "health"; title: "How's the computer?"; implicitWidth: 600; implicitHeight: 580
    property var list: null
    property string problem: ""
    Component.onCompleted: ask.ask(["health"])
    readonly property int bad: (list ?? []).filter(x => x.level > 0).length
    Asks { id: ask; onSaid: j => { win.problem = j.error ?? ""; if (j.list) win.list = j.list } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: win.list === null ? "How's the computer?" : win.bad === 0 ? "It's doing fine" : win.bad === 1 ? "One thing to look at" : win.bad + " things to look at"; warn: win.problem !== ""; about: win.problem || (win.list === null ? "Looking" : "It only looks, and changes nothing")
            PillButton { icon: "refresh"; text: "Look again"; busy: ask.running; onClicked: ask.ask(["health"]) }
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: col.height; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: parent.width; spacing: 6
                Repeater {
                    model: win.list ?? []
                    Rectangle {
                        id: row
                        required property var modelData
                        readonly property color ink: [Theme.green, Theme.yellow, Theme.red][modelData.level]
                        width: col.width; height: words.implicitHeight + 22; radius: Theme.r(16); color: Theme.alpha(modelData.level ? ink : Theme.text, modelData.level ? 0.12 : 0.045)
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 } spacing: 12
                            Icon { name: ["check", "info", "warning"][row.modelData.level]; size: 20; color: row.ink }
                            ColumnLayout {
                                id: words
                                spacing: 1; Layout.fillWidth: true
                                Label { text: row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Label { text: row.modelData.why; color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
                                Label { visible: text !== ""; text: row.modelData.what; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }
        }
    }
}
