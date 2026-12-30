import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Covers the screen while the wrong thing is in front. The windows below stay as they are
PanelWindow {
    id: c
    property string icon
    property string title
    property string about
    default property alias more: row.data
    screen: Lumen.focusedScreen()
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"; exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "lumen-cover"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Rectangle {
        anchors.fill: parent; color: Theme.alpha(Theme.bg, 0.97)
        opacity: 0; Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: Theme.ms(250) } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: e => e.accepted = true }
        ColumnLayout {
            anchors.centerIn: parent; spacing: 10
            Icon { Layout.alignment: Qt.AlignHCenter; name: c.icon; size: 46; color: Theme.accent }
            Label { Layout.alignment: Qt.AlignHCenter; text: c.title; font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold }
            Label { Layout.alignment: Qt.AlignHCenter; text: c.about; color: Theme.subtext; font.pixelSize: Theme.px(14) }
            RowLayout { id: row; Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 14; spacing: 8 }
        }
    }
}
