import QtQuick
import QtQuick.Layouts
import ".."

// A window that asks which friend. Above the list is what goes there
ExtraWindow {
    id: win
    property string knows                // what the forum has to be able to do
    property bool ready: true            // there's something to send
    property string button: "Send"
    property string done: "Sent"
    property string nobody: "Nobody yet. People you follow show up here once they follow you too"
    property var list: Forum.friends
    property var sent: []                // ids
    property int busy: 0
    property string said: ""
    property Component top
    property var line: f => f.online ? "Online" : ""
    signal picked(var friend)
    function took(id, a) { busy = 0; said = a.error ?? ""; if (!a.error) sent = [...sent, id] }
    implicitWidth: 430; implicitHeight: 470
    readonly property bool ok: Forum.knows(knows)
    ColumnLayout {
        anchors.fill: parent; spacing: 11
        Label { text: win.title; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
        Loader { Layout.fillWidth: true; sourceComponent: win.top; visible: active; active: win.top !== null }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.said ? Theme.red : Theme.subtext
                text: win.said || (!Forum.on ? "Connect the forum first, in Settings" : !win.ok ? "The forum can't do this yet. It comes with its next version" : win.list.length ? "" : win.nobody) }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            model: win.ok ? win.list.slice().sort((a, b) => b.online - a.online || a.name.localeCompare(b.name)) : []
            delegate: RowLayout {
                id: f
                required property var modelData
                width: ListView.view.width; height: 50; spacing: 11
                ForumFace { name: f.modelData.name; size: 34; Layout.leftMargin: 2 }
                ColumnLayout {
                    spacing: 0; Layout.fillWidth: true
                    Label { text: f.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label { visible: text !== ""; text: win.line(f.modelData); color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                }
                PillButton {
                    readonly property bool did: win.sent.includes(f.modelData.id)
                    implicitHeight: 30; text: did ? win.done : win.button; icon: did ? "check" : ""; primary: !did; busy: win.busy === f.modelData.id
                    enabled: win.ready && !did && !win.busy
                    onClicked: { win.said = ""; win.busy = f.modelData.id; win.picked(f.modelData) }
                }
            }
        }
    }
}
