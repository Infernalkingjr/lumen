import QtQuick
import QtQuick.Effects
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

        property string current: Zen.wall || (Extras.on("wallscreens") ? Walls.path(modelData.name) : Lumen.wallpaper)
        property bool showA: true
        readonly property size decode: Qt.size(modelData.width * modelData.devicePixelRatio,
                                               modelData.height * modelData.devicePixelRatio)
        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property bool playing: !(monitor?.activeWorkspace?.hasFullscreen ?? false) && !Sys.locked && !Game.on && !LowPower.on

        // ---------- for the extras ----------
        property int whole: 0        // how many extras paint all of it, so what's behind can rest
        readonly property var wins: Extras.walls.length || Extras.on("wallblur") ? monitor?.activeWorkspace?.toplevels.values ?? [] : []
        readonly property bool seen: playing && !wins.some(t => t.lastIpcObject.floating === false)      // no tiled windows on it either
        readonly property bool soft: Extras.on("wallblur") && wins.length > 0
        readonly property bool leans: Extras.on("wallmouse")
        readonly property bool slides: Extras.on("wallpan")
        readonly property bool long: Extras.on("longwall") && !whole        // one long picture, and each workspace has its own part of it
        readonly property real across: { const w = (showA ? a : b).aspect * height / Math.max(1, width); return long && w > 0 ? Math.max(1.3, Math.min(6, w)) : 1 }
        readonly property real room: (leans ? 0.012 : 0) + (slides ? 0.05 : 0)      // how much further than the screen it goes, on each side
        readonly property int space: monitor?.activeWorkspace?.id ?? 1
        Connections { target: Extras.walls.length || Extras.on("wallblur") ? Hyprland : null; function onRawEvent(e) { if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode"].includes(e.name)) ask.restart() } }
        Timer { id: ask; interval: 160; onTriggered: Hyprland.refreshToplevels() }
        HoverHandler { id: mouse; enabled: win.leans && !LowPower.on }

        onCurrentChanged: swap()
        Component.onCompleted: swap()
        function swap() {
            if (!current) return;
            const next = showA ? b : a;
            if (next.path === current) { showA = !showA; return }
            next.path = current;
        }

        Item {
        id: pic
        width: win.width * win.across; height: win.height
        scale: 1 + win.room * 2
        x: win.across > 1 ? -win.width * (win.across - 1) * Math.min(1, (Math.max(1, win.space) - 1) / (Extras.opt("longwall", "parts") - 1)) : win.width * ((win.slides ? 0.05 - 0.1 * Math.min(1, (Math.max(1, win.space) - 1) / 4) : 0) + (win.leans && mouse.hovered ? 0.024 * (0.5 - mouse.point.position.x / win.width) : 0))
        y: win.leans && mouse.hovered ? win.height * 0.024 * (0.5 - mouse.point.position.y / win.height) : 0
        Behavior on x { NumberAnimation { duration: Theme.ms(win.slides || win.long ? 520 : 380); easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.ms(380); easing.type: Easing.OutCubic } }
        property real blur: win.soft ? 1 : 0
        Behavior on blur { NumberAnimation { duration: Theme.ms(320); easing.type: Easing.OutCubic } }
        layer.enabled: blur > 0
        layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blur: pic.blur; blurMax: Extras.opt("wallblur", "much") === "lots" ? 64 : 32 }
        WallLayer {
            id: a
            anchors.fill: parent
            decode: win.decode
            visible: !win.whole
            playing: win.playing && win.showA && !win.whole && !win.soft
            opacity: win.showA ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(Zen.slow ? 2200 : 700); easing.type: Easing.InOutQuad } }
            onReadyChanged: if (ready && !win.showA && path === win.current) { win.showA = true; cleanup.restart() }
        }
        WallLayer {
            id: b
            anchors.fill: parent
            decode: win.decode
            visible: !win.whole
            playing: win.playing && !win.showA && !win.whole && !win.soft
            opacity: win.showA ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.ms(Zen.slow ? 2200 : 700); easing.type: Easing.InOutQuad } }
            onReadyChanged: if (ready && win.showA && path === win.current) { win.showA = false; cleanup.restart() }
        }
        // extras that draw over the wallpaper
        Repeater {
            model: ScriptModel { values: Zen.wall ? [] : Extras.walls.map(e => e.file) }
            Loader { required property string modelData; anchors.fill: parent; z: item?.level ?? 0; Component.onCompleted: setSource("extras/" + modelData, { win: win }) }     // win.playing: false while nobody can see it
        }
        }
        // After the fade, unload the hidden wall so an old video or shader
        // doesn't keep running behind the new one.
        Timer {
            id: cleanup
            interval: Zen.slow ? 2300 : 800
            onTriggered: (win.showA ? b : a).path = ""
        }
    }
}
