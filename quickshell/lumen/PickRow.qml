import QtQuick
import QtQuick.Layouts

// One thing in a list: an icon, a name, a few words, and buttons on the right.
Rectangle {
    id: r
    property string icon
    property string title
    property string about
    property bool on: false
    property bool busy: false
    default property alias more: slot.data
    signal clicked()
    implicitHeight: 46; radius: Theme.r(14)
    color: on ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.text, m.containsMouse ? 0.1 : 0.05)
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.clicked() }
    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
        spacing: 10
        Icon { id: pic; name: r.busy ? "progress_activity" : r.icon; size: 19; filled: r.on; color: r.on ? Theme.accent : Theme.text
               RotationAnimation on rotation { running: r.busy; from: 0; to: 360; loops: Animation.Infinite; duration: 900; onStopped: pic.rotation = 0 } }
        ColumnLayout {
            spacing: 0; Layout.fillWidth: true
            Label { text: r.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label { visible: text !== ""; text: r.about; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
        }
        RowLayout { id: slot; spacing: 2; Layout.fillWidth: false }
    }
}
