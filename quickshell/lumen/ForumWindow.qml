import QtQuick
import Quickshell
import Quickshell.Hyprland

// The forum in a window of its own.
FloatingWindow {
    id: win
    title: "Lumen Forum"
    implicitWidth: 960; implicitHeight: 660
    minimumSize: Qt.size(560, 400)
    color: "transparent"
    onVisibleChanged: if (!visible) Forum.windowOpen = false
    onClosed: Forum.windowOpen = false
    Connections { target: Forum; function onRaise() { const t = Hyprland.toplevels.values.find(t => t.title === win.title); if (t) Lumen.dispatch(`hl.dsp.focus({ window = "address:0x${t.address}" })`) } }
    Rectangle {
        anchors.fill: parent; color: Theme.alpha(Theme.bg, 0.94); focus: true
        Keys.onEscapePressed: Forum.windowOpen = false
        Loader { active: !Zen.chatsOff; anchors { fill: parent; margins: 14 } sourceComponent: ForumView { inWindow: true } }
        Loader { active: Zen.chatsOff; anchors.centerIn: parent; width: 400; source: "ZenForum.qml" }
    }
}
