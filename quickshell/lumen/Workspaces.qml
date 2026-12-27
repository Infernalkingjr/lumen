import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland

// Pills: the focused workspace is a long accent pill, busy ones are bright dots.
Item {
    id: root
    readonly property var all: Hyprland.workspaces.values
    readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int count: Math.max(5, ...all.filter(w => w.id > 0).map(w => w.id))

    implicitWidth: row.implicitWidth
    implicitHeight: 28

    

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Repeater {
            model: root.count
            Rectangle {
                id: pill
                required property int index
                readonly property int wsId: index + 1
                readonly property var ws: root.all.find(w => w.id === wsId)
                readonly property bool isFocused: wsId === root.focusedId
                readonly property bool busy: ws !== undefined && (ws.toplevels?.values?.length ?? 1) > 0
                readonly property bool urgent: ws?.urgent ?? false
                anchors.verticalCenter: parent.verticalCenter
                width: isFocused ? 26 : 10
                height: 10
                radius: 5
                color: urgent ? Theme.red : isFocused ? Theme.accent : busy ? Theme.text : Theme.alpha(Theme.text, 0.25)
                Behavior on width { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                Behavior on color { ColorAnimation { duration: Theme.ms(200) } }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + pill.wsId + " })")
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent; z: -1
        onWheel: e => Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + (e.angleDelta.y < 0 ? "e+1" : "e-1") + "\" })")
    }
}
