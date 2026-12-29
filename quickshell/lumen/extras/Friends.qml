import QtQuick
import QtQuick.Layouts
import ".."

ExtraWindow {
    id: win
    extra: "friends"; title: "Friends"; implicitWidth: 460; implicitHeight: 560
    property string said: ""
    readonly property bool ok: Forum.knows("status")
    readonly property var order: Forum.friends.slice().sort((a, b) => b.online - a.online || a.name.localeCompare(b.name))
    function status(s) { Forum.send({ do: "me", status: s, hours: hours.now }, a => { if (!win) return; win.said = a.error ?? ""; if (!a.error) Forum.mine = Object.assign({}, Forum.mine, { status: s }) }) }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        Label { text: "Your status"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
        Label { visible: !win.ok; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: Forum.on ? "The forum can't do this yet. It comes with its next version" : "Connect the forum first, in Settings" }
        Flow {
            visible: win.ok; Layout.fillWidth: true; spacing: 6
            Repeater { model: ["In class", "Doing homework", "Gaming", "Busy", "Away", "Asleep"]; PillButton { required property string modelData; implicitHeight: 30; text: modelData; primary: Forum.mine.status === modelData; onClicked: win.status(primary ? "" : modelData) } }
        }
        Rectangle {
            visible: win.ok; Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: own
                anchors { fill: parent; leftMargin: 13; rightMargin: 13 }
                focus: true; verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 40; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                text: Forum.mine.status ?? ""
                Keys.onReturnPressed: win.status(text.trim())
                Label { anchors.fill: parent; visible: !own.text; text: "Or in your own words, then Enter"; color: Theme.muted }
            }
        }
        RowLayout {
            id: hours
            property int now: 0
            visible: win.ok; spacing: 6
            Label { text: "For"; color: Theme.subtext }
            Repeater { model: [[0, "As long as I like"], [1, "1 hour"], [4, "4 hours"], [8, "8 hours"]]; PillButton { required property var modelData; implicitHeight: 27; text: modelData[1]; primary: hours.now === modelData[0]; onClicked: { hours.now = modelData[0]; if (Forum.mine.status) win.status(Forum.mine.status) } } }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; text: win.said || (win.ok ? "Everyone on the forum can see it" : ""); color: win.said ? Theme.red : Theme.subtext; font.pixelSize: Theme.px(11) }
        RowLayout {
            visible: win.ok; Layout.fillWidth: true; Layout.topMargin: 4
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: "Show friends when I'm online"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { text: "Only people you follow who follow you too"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            }
            Switch { on: Forum.mine.online === true; onToggled: Forum.setMine({ online: !on }) }
        }
        Label { visible: win.ok; text: "Friends"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.topMargin: 6 }
        Label { visible: win.ok && !Forum.friends.length; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: "Nobody yet. People you follow show up here once they follow you too" }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            model: win.ok ? win.order : []
            delegate: Item {
                id: f
                required property var modelData
                width: ListView.view.width; height: 52
                RowLayout {
                    anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
                    spacing: 11
                    ForumFace {
                        name: f.modelData.name; size: 36
                        Rectangle { visible: f.modelData.online; width: 12; height: 12; radius: 6; color: Theme.green; border.width: 2; border.color: Theme.bg; anchors { right: parent.right; bottom: parent.bottom } }
                    }
                    ColumnLayout {
                        spacing: 1; Layout.fillWidth: true
                        Label { text: f.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { visible: text !== ""; text: [f.modelData.online ? "Online" : "", f.modelData.status].filter(x => x).join(" · "); color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                    }
                    PillButton { id: poke; visible: f.modelData.poke; implicitHeight: 30; text: "Poke"; onClicked: Forum.send({ do: "poke", id: f.modelData.id }, a => { if (win) { win.said = a.error ?? ""; if (!a.error) poke.text = "Poked" } }) }
                    PillButton { implicitHeight: 30; icon: "chat"; onClicked: { Forum.start([f.modelData.id], ""); Extras.shut("friends"); Lumen.panel = "forum" } }
                }
            }
        }
    }
}
