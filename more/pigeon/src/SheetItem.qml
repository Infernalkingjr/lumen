import QtQuick
import QtQuick.Controls.Basic

MenuItem {
    id: item
    property bool shown: true
    property color dot: "transparent"
    visible: shown
    height: shown ? 36 : 0
    // A few quiet words on the right, such as a time.
    property string note: ""
    contentItem: Item {
      Text { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } visible: item.note !== ""; text: item.note; color: win.soft; font.pixelSize: 12 }
      Row {
        height: parent.height
        spacing: 10
        leftPadding: 4
        Icon { visible: item.icon.name !== ""; name: item.icon.name; size: 18; color: win.soft; anchors.verticalCenter: parent.verticalCenter }
        Rectangle { visible: item.dot.a > 0; width: 8; height: 8; radius: 4; color: item.dot; anchors.verticalCenter: parent.verticalCenter }
        Text { text: item.text; textFormat: Text.PlainText; color: item.enabled ? win.ink : win.soft; font.pixelSize: item.enabled ? 14 : 12; anchors.verticalCenter: parent.verticalCenter }
      }
    }
    background: Rectangle { radius: 10; color: item.highlighted ? win.veil(.1) : "transparent" }
}
