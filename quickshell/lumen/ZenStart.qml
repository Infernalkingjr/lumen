import QtQuick
import Quickshell
import Quickshell.Wayland

// The screen goes quiet for a moment, and everything changes behind it. Clicks and keys go through
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"; exclusionMode: ExclusionMode.Ignore; mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-zen"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Rectangle {
            id: veil
            anchors.fill: parent; color: Theme.bg; opacity: 0
            Column {
                anchors.centerIn: parent; spacing: 12
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "spa"; size: 54; filled: true; color: "#5fb98a" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: Zen.name; font.family: Theme.big; font.pixelSize: Theme.bigPx(46); font.weight: Font.DemiBold }
            }
        }
        SequentialAnimation {
            running: true
            NumberAnimation { target: veil; property: "opacity"; to: 1; duration: Theme.ms(700); easing.type: Easing.InOutQuad }
            ScriptAction { script: Zen.begin() }
            PauseAnimation { duration: Theme.ms(600) }
            NumberAnimation { target: veil; property: "opacity"; to: 0; duration: Theme.ms(1500); easing.type: Easing.InOutQuad }
            ScriptAction { script: Zen.entering = false }
        }
    }
}
