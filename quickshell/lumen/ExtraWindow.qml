import QtQuick
import Quickshell

// The window of a tool: ExtraWindow { extra: "graph"; title: "Graph"; implicitWidth: 520; implicitHeight: 420; … }
// Escape or closing it puts the tool away. One size, so Hyprland lets it float.
FloatingWindow {
    id: win
    property string extra
    default property alias inside: body.data
    visible: true
    color: "transparent"
    minimumSize: Qt.size(implicitWidth, implicitHeight); maximumSize: Qt.size(implicitWidth, implicitHeight)
    onClosed: Extras.shut(extra)
    Rectangle {
        anchors.fill: parent; color: Theme.alpha(Theme.bg, 0.96)
        FocusScope { id: body; anchors { fill: parent; margins: 18 } focus: true; Keys.onEscapePressed: Extras.shut(win.extra) }
    }
}
