import QtQuick
import ".."

// A thin line along the island while you point at it: where the song is. Drag it to go somewhere else in it
Item {
    id: s
    property var win
    property Item island
    readonly property var player: win.player
    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property bool here: win.mode === "hover" && length > 1 && (player?.canSeek ?? false)
    property real at: 0
    visible: here || grab.pressed
    onHereChanged: if (here) at = player.position
    function clock(t) { t = Math.max(0, Math.round(t)); const m = Math.floor(t / 60) % 60, h = Math.floor(t / 3600); return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(t % 60).padStart(2, "0") }
    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: s.visible && !grab.pressed; onTriggered: s.at = s.player?.position ?? 0 }
    Item {
        id: line
        readonly property real cut: Math.max(14, s.island.radius)
        x: s.island.x + cut; width: Math.max(1, s.island.width - 2 * cut); height: 9
        y: s.win.bottom ? s.island.y + s.island.height - s.island.bodyHeight : s.island.y + s.island.height - height
        readonly property real part: s.length > 0 ? Math.max(0, Math.min(1, s.at / s.length)) : 0
        readonly property bool big: grab.containsMouse || grab.pressed
        Rectangle {
            id: groove
            width: parent.width; height: line.big ? 5 : 2; radius: Theme.r(height / 2); y: s.win.bottom ? 1 : parent.height - height - 1; color: Theme.alpha(Theme.text, 0.16)
            Behavior on height { NumberAnimation { duration: Theme.ms(120) } }
            Rectangle { width: parent.width * line.part; height: parent.height; radius: parent.radius; color: Theme.accent }
        }
        MouseArea {
            id: grab
            anchors { fill: parent; leftMargin: -6; rightMargin: -6 } hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
            function to(x) { s.at = Math.max(0, Math.min(1, (x - 6) / line.width)) * s.length }
            onPressed: e => to(e.x)
            onPositionChanged: e => { if (pressed) to(e.x) }
            onReleased: if (s.player) s.player.position = s.at
        }
        Rectangle {
            visible: grab.pressed; x: Math.max(0, Math.min(line.width - width, line.width * line.part - width / 2)); y: s.win.bottom ? -height - 8 : line.height + 6
            width: when.implicitWidth + 18; height: 24; radius: Theme.r(12); color: Theme.ground
            Label { id: when; anchors.centerIn: parent; text: s.clock(s.at) + " / " + s.clock(s.length); font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
        }
    }
}
