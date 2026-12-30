import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// A small card at the edge of the screen across from the island. It doesn't take the keyboard
PanelWindow {
    id: w
    property string name: "nudge"
    property real wide: 420
    property bool typing: false
    default property alias inside: body.data
    screen: Lumen.focusedScreen()
    anchors.bottom: Prefs.place !== "bottom"; anchors.top: Prefs.place === "bottom"
    readonly property real under: { let y = 48; for (const o of School.nudges) { if (o === w) break; y += o.implicitHeight + 10 } return y }
    margins { bottom: under; top: under }
    Component.onCompleted: School.nudges = [...School.nudges, w]
    Component.onDestruction: School.nudges = School.nudges.filter(o => o !== w)
    implicitWidth: wide; implicitHeight: body.childrenRect.height + 36; color: "transparent"; exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-" + name; WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    Rectangle {
        anchors.fill: parent; radius: Theme.r(26); color: Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
        opacity: 0; Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: Theme.ms(300) } }
        Item { id: body; anchors { fill: parent; margins: 18 } }
    }
}
