import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// After logging in, the desktop comes out of the theme's colour instead of jumping in. Once for each login, not when Lumen starts again
Scope {
    id: root
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
    property bool on: false
    property real dark: 1
    FileView { id: mark; path: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-faded"; blockLoading: true; printErrors: false }
    Component.onCompleted: { const was = mark.text().trim(); mark.setText(session + "\n"); if (was !== session && Theme.ms(1)) { on = true; go.start() } }
    // only when it was on at the login: switching it on later isn't one
    SequentialAnimation { id: go; PauseAnimation { duration: 350 } NumberAnimation { target: root; property: "dark"; to: 0; duration: 1100; easing.type: Easing.InOutCubic } onFinished: root.on = false }
    Variants { model: root.on ? Quickshell.screens : []; Overlay { required property var modelData; screen: modelData; Rectangle { anchors.fill: parent; color: Theme.bg; opacity: root.dark } } }
}
