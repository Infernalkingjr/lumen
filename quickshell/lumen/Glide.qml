import QtQuick

// One thing in a row or list (see GlideAll): when it's put somewhere else it glides there, and when it's new it pops in.
// Only how it's drawn moves. It's really there already, so clicks land where it will be
Matrix4x4 {
    id: g
    required property Item of
    required property var all            // the GlideAll
    property real dx: 0
    property real dy: 0
    property real s: 1
    property real lastX
    property real lastY
    property bool fresh: true            // it has no place yet
    readonly property real posX: all.down ? 0 : of.x - all.origin
    readonly property real posY: all.down ? of.y : 0
    matrix: Qt.matrix4x4(s, 0, 0, dx + of.width / 2 * (1 - s), 0, s, 0, dy + of.height / 2 * (1 - s), 0, 0, 1, 0, 0, 0, 0, 1)

    onPosXChanged: { if (moves(posX - lastX)) { dx += lastX - posX; slide.restart() } lastX = posX }
    onPosYChanged: {
        if (moves(posY - lastY)) { dy += lastY - posY; slide.restart() }
        else if (Motion.on && fresh && all.unfolds && all.since() < 200) { dy = -posY * 0.7; slide.restart() }
        lastY = posY;
    }
    function moves(d) { return Motion.on && !fresh && of.visible && Math.abs(d) > 0.5 && Math.abs(d) < 1200 }
    // Everything also "becomes visible" together with the row it's in. That's no reason to pop
    function came() {
        if (!of.visible) return;
        fresh = true; placed.restart();
        if (Motion.on && all.pops && all.since() > 120) { s = 0; pop.restart() }
    }
    property var watch: Connections { target: g.of; function onVisibleChanged() { if (g.of.visible) Qt.callLater(g.came); else { g.fresh = true; slide.stop(); pop.stop(); g.dx = 0; g.dy = 0; g.s = 1 } } }
    property var timer: Timer { id: placed; interval: 50; onTriggered: g.fresh = false }
    property var sliding: ParallelAnimation {
        id: slide
        NumberAnimation { target: g; property: "dx"; to: 0; duration: g.all.time; easing.type: Easing.OutQuint }
        NumberAnimation { target: g; property: "dy"; to: 0; duration: g.all.time; easing.type: Easing.OutQuint }
    }
    property var popping: NumberAnimation { id: pop; target: g; property: "s"; to: 1; duration: Motion.pop; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
    Component.onCompleted: { lastX = posX; lastY = posY; Qt.callLater(came) }
}
