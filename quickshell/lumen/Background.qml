import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// The wallpaper, drawn by the shell itself, with a crossfade between walls.
// Pictures, GIFs, videos and live shader wallpapers all work (see WallLayer).
// Animated walls pause while a window is fullscreen on that screen, the screen is locked, or in game mode or low power.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "lumen-wallpaper"
        color: Theme.bg

        IdleInhibitor { window: win; enabled: Sys.stayAwake }

        property string current: Lumen.wallpaper
        property bool showA: true
        readonly property size decode: Qt.size(modelData.width * modelData.devicePixelRatio,
                                               modelData.height * modelData.devicePixelRatio)
        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property bool playing: !(monitor?.activeWorkspace?.hasFullscreen ?? false) && !Sys.locked && !Game.on && !LowPower.on

        onCurrentChanged: swap()
        Component.onCompleted: swap()
        function swap() {
            if (!current) return;
            const next = showA ? b : a;
            if (next.path === current) { showA = !showA; return }
            next.path = current;
        }

        WallLayer {
            id: a
            anchors.fill: parent
            decode: win.decode
            playing: win.playing && win.showA
            opacity: win.showA ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(700); easing.type: Easing.InOutQuad } }
            onReadyChanged: if (ready && !win.showA && path === win.current) { win.showA = true; cleanup.restart() }
        }
        WallLayer {
            id: b
            anchors.fill: parent
            decode: win.decode
            playing: win.playing && !win.showA
            opacity: win.showA ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.ms(700); easing.type: Easing.InOutQuad } }
            onReadyChanged: if (ready && win.showA && path === win.current) { win.showA = false; cleanup.restart() }
        }
        // After the fade, unload the hidden wall so an old video or shader
        // doesn't keep running behind the new one.
        Timer {
            id: cleanup
            interval: 800
            onTriggered: (win.showA ? b : a).path = ""
        }
    }
}
