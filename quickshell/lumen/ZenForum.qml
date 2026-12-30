import QtQuick
import QtQuick.Layouts

// What's in the forum's place while its chats are off
Item {
    implicitHeight: col.implicitHeight
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
        spacing: 8
        Label { text: "Chats are off"; font.pixelSize: Theme.px(20); font.weight: Font.Bold }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: "New messages are still there when " + Zen.name + " ends." }
        PillButton { Layout.topMargin: 6; text: "Leave " + Zen.name; onClicked: Zen.leave() }
    }
}
