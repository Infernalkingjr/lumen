import QtQuick
import QtQuick.Layouts

// The call, on every page other than Calls.
Rectangle {
    id: bar
    objectName: "callBar"
    implicitHeight: 54
    radius: 27
    color: win.veil(.08)
    Accessible.role: Accessible.AlertMessage
    Accessible.name: names.text + ", " + phone.stage
    RowLayout {
        anchors { fill: parent; leftMargin: 18; rightMargin: 10 }
        spacing: 6
        Icon { name: phone.claude ? "smart_toy" : phone.ringing ? "ring_volume" : "call"; size: 20; filled: true; color: theme.accent }
        Column {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Text { id: names; width: parent.width; text: phone.title; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Text {
                width: parent.width; textFormat: Text.PlainText; color: win.soft; font.pixelSize: 12; elide: Text.ElideRight
                text: [phone.stage, phone.ringing && phone.now.name ? phone.now.number : "", phone.where, phone.state.waiting ? qsTr("%1 is calling too").arg(phone.nameOf(phone.state.waiting)) : ""].filter(x => x).join(" · ")
            }
            TapHandler { onTapped: win.view = "calls" }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        Btn { objectName: "barAnswer"; visible: phone.ringing; text: qsTr("Answer"); icon: "call"; primary: true; onClicked: phone.answer() }
        Btn { objectName: "barClaude"; visible: phone.ringing; text: qsTr("Let Claude answer"); onClicked: { phone.letClaude(); win.view = "calls" } }
        Btn { objectName: "barDecline"; visible: phone.ringing; text: qsTr("Decline"); onClicked: phone.decline() }
        Btn { visible: phone.claude; text: phone.claudeTalks ? qsTr("Take over") : qsTr("Give back"); onClicked: phone.turns() }
        IconBtn { objectName: "barMute"; visible: phone.live && phone.now.state === "active" && !phone.state.onPhone; icon: phone.state.muted ? "mic_off" : "mic"; on: phone.state.muted; tip: on ? qsTr("Unmute") : qsTr("Mute"); onClicked: phone.mute() }
        IconBtn { visible: phone.live && !phone.ringing; icon: "dialpad"; tip: qsTr("Open the call"); onClicked: win.view = "calls" }
        Btn { objectName: "barHangUp"; visible: phone.live && !phone.ringing; text: qsTr("Hang up"); icon: "call_end"; onClicked: phone.hangUp() }
    }
}
