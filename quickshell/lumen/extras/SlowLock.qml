import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// The screen gets dark slowly in the last seconds before it locks, so you can still move the mouse. It doesn't lock anything itself
Scope {
    id: root
    readonly property int last: 20   // seconds
    property real dark: 0
    readonly property bool going: idle.isIdle && !Sys.locked
    IdleMonitor { id: idle; timeout: Math.max(30, Extras.opt("slowlock", "after") * 60 - root.last); respectInhibitors: true }
    onGoingChanged: if (going) { back.stop(); down.restart() } else { down.stop(); back.restart() }
    NumberAnimation { id: down; target: root; property: "dark"; to: 0.85; duration: root.last * 1000; easing.type: Easing.InQuad }
    NumberAnimation { id: back; target: root; property: "dark"; to: 0; duration: Theme.ms(250) }
    Variants { model: root.dark > 0 ? Quickshell.screens : []; Overlay { required property var modelData; screen: modelData; Rectangle { anchors.fill: parent; color: "black"; opacity: root.dark } } }
}
