import QtQuick
import Quickshell
import ".."

// Late in the evening the island yawns every now and then: two eyes close, a mouth opens, and it's gone again
Item {
    id: y
    property var win
    property Item island
    readonly property int from: Extras.opt("yawn", "from")
    readonly property bool late: { const h = clock.date.getHours(); return h < 5 || (from > 5 && h >= from) || (from <= 5 && h >= from && h < 5) }
    readonly property bool can: late && win.visible && win.mode === "compact" && !win.fullscreen && !Sys.locked && !Game.on && Theme.ms(100) > 0
    property real t: 0               // 0…1 through one yawn
    readonly property real open: { const k = Math.max(0, Math.min(1, (t - 0.18) / 0.62)); return Math.pow(Math.sin(k * Math.PI), 0.7) }
    readonly property real shown: Math.min(1, t * 9, (1 - t) * 9)
    visible: t > 0 && t < 1
    onCanChanged: if (!can) { run.stop(); t = 0 }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Timer { interval: 15000; running: y.can; onTriggered: run.restart() }
    Timer { interval: 9 * 60000; repeat: true; running: y.can; onTriggered: run.restart() }
    NumberAnimation { id: run; target: y; property: "t"; from: 0; to: 1; duration: 3400 }
    Rectangle {
        id: face
        readonly property real big: y.open * 24
        x: y.island.x - y.open * 5; width: y.island.width + y.open * 10; height: y.island.bodyHeight + big
        y: y.win.bottom ? y.island.y + y.island.height - y.island.bodyHeight - big : y.island.y + y.island.height - y.island.bodyHeight
        radius: Math.min(height / 2, y.island.radius + big / 3); color: Theme.ground; opacity: y.shown
        topLeftRadius: y.win.attached && !y.win.bottom ? 0 : radius; topRightRadius: topLeftRadius; bottomLeftRadius: y.win.attached && y.win.bottom ? 0 : radius; bottomRightRadius: bottomLeftRadius
        Canvas {
            id: cv
            anchors.centerIn: parent; width: 120; height: 60
            readonly property real o: Math.round(y.open * 40) / 40
            onOChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const c = getContext("2d"), m = 60, h = 30; c.reset(); c.strokeStyle = Theme.text; c.lineWidth = 3; c.lineCap = "round";
                for (const s of [-1, 1]) { const x = m + s * 32, e = h - 3 - o * 7; c.beginPath(); c.moveTo(x - 7, e); c.quadraticCurveTo(x, e + 6 - o * 11, x + 7, e); c.stroke() }
                const w = 11 + o * 5, k = 2 + o * 19; c.fillStyle = Theme.text; c.beginPath(); c.ellipse(m - w, h + 1 - k * 0.55, w * 2, k * 1.7); c.fill();
                if (o > 0.35) { c.save(); c.beginPath(); c.ellipse(m - w, h + 1 - k * 0.55, w * 2, k * 1.7); c.clip(); c.fillStyle = Theme.red; c.beginPath(); c.ellipse(m - w * 0.75, h + 1 + k * 0.55, w * 1.5, k); c.fill(); c.restore() }
            }
        }
    }
}
