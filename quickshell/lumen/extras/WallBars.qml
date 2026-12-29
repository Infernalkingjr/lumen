import QtQuick
import Quickshell.Hyprland
import ".."

// Bars on the wallpaper that follow the music (Bands.qml listens). They're gone while nothing plays or windows are in front.
Item {
    id: w
    property var win
    readonly property var space: win?.monitor?.activeWorkspace ?? null
    readonly property bool covered: space?.toplevels.values.some(t => t.lastIpcObject.floating === false) ?? false
    readonly property bool seen: (win?.playing ?? false) && !covered && Play.playing
    property bool counted: false
    onSeenChanged: count(seen)
    Component.onCompleted: { Hyprland.refreshToplevels(); count(seen) }
    Component.onDestruction: count(false)
    function count(v) { if (v === counted) return; counted = v; Bands.wanted += v ? 1 : -1 }
    // Quickshell only learns if a window floats when asked
    Connections { target: Hyprland; function onRawEvent(e) { if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode"].includes(e.name)) ask.restart() } }
    Timer { id: ask; interval: 150; onTriggered: Hyprland.refreshToplevels() }

    readonly property string place: Extras.opt("wallbars", "place")
    readonly property bool mid: place === "middle"
    readonly property color tint: Extras.opt("wallbars", "colour") === "white" ? "white" : Theme.accent
    readonly property color tint2: Extras.opt("wallbars", "colour") === "two" ? Theme.accent2 : tint
    readonly property real tall: height * ({ small: 0.12, normal: 0.22, big: 0.4 })[Extras.opt("wallbars", "size")]
    visible: opacity > 0; opacity: seen && Bands.levels.length ? 0.75 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.ms(500) } }
    Repeater {
        model: w.visible ? Bands.count : 0
        Rectangle {
            required property int index
            readonly property real step: w.width * (w.mid ? 0.6 : 1) / Bands.count
            readonly property real level: Bands.levels[index] ?? 0
            x: (w.mid ? w.width * 0.2 : 0) + index * step + step * 0.2; width: step * 0.6
            height: Math.max(w.mid ? width : 3, w.tall * level); radius: Prefs.corners === "square" ? 0 : Math.min(width / 2, 8)
            y: w.mid ? (w.height - height) / 2 : w.place === "top" ? -radius : w.height - height + radius
            color: Theme.mix(w.tint, w.tint2, index / Bands.count)
        }
    }
}
