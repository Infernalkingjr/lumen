import QtQuick
import ".."

// Paint where you click the wallpaper. The last 24 stay for a while, then fade
Item {
    id: s
    property var win
    readonly property int level: 2
    property int count: 0
    ListModel { id: blots }
    TapHandler { onTapped: e => { blots.append({ px: e.position.x, py: e.position.y, seed: 1 + Math.floor(Math.random() * 2e9), hue: s.count++ % 6 }); if (blots.count > 24) blots.remove(0) } }
    Repeater {
        model: blots
        Canvas {
            id: c
            required property real px
            required property real py
            required property int seed
            required property int hue
            required property int index
            readonly property color ink: [Theme.accent, Theme.yellow, Theme.green, Theme.red, Theme.cyan, Theme.magenta][hue]
            width: 360; height: 420; x: px - 180; y: py - 180; transformOrigin: Item.Center
            onPaint: {
                const g = getContext("2d"); g.reset(); let sd = seed; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647;
                const blob = (x, y, r, bumps, rough) => { const pts = []; for (let i = 0; i < bumps; i++) { const a = i / bumps * 6.2832, q = r * (1 - rough / 2 + rough * rnd()); pts.push([x + Math.cos(a) * q, y + Math.sin(a) * q]) } g.beginPath(); for (let i = 0; i < bumps; i++) { const p = pts[i], n = pts[(i + 1) % bumps], m = [(p[0] + n[0]) / 2, (p[1] + n[1]) / 2]; if (!i) { const l = pts[bumps - 1]; g.moveTo((l[0] + p[0]) / 2, (l[1] + p[1]) / 2) } g.quadraticCurveTo(p[0], p[1], m[0], m[1]) } g.closePath(); g.fill() };
                const R = 40 + 24 * rnd(); g.fillStyle = Qt.darker(ink, 1.18); g.strokeStyle = g.fillStyle; blob(180, 182, R, 15, 0.5); g.fillStyle = ink; g.strokeStyle = ink;
                g.lineCap = "round"; for (let i = 0; i < 9; i++) { const a = rnd() * 6.2832, l = R * (1.1 + rnd() * 1.1), w = 3 + 8 * rnd(), x = 180 + Math.cos(a) * l, y = 180 + Math.sin(a) * l; g.lineWidth = w; g.beginPath(); g.moveTo(180 + Math.cos(a) * R * 0.6, 180 + Math.sin(a) * R * 0.6); g.lineTo(x, y); g.stroke(); blob(x, y, w * (0.8 + rnd() * 0.7), 9, 0.3) }
                sd = seed; rnd(); blob(180, 180, R, 15, 0.5);
                for (let i = 0; i < 26; i++) { const a = rnd() * 6.2832, l = R * (1.3 + 2.2 * rnd() * rnd() + 0.3), q = 1 + 6 * rnd() * rnd(); blob(180 + Math.cos(a) * l, 180 + Math.sin(a) * l, q, 8, 0.25) }
                for (let i = 0; i < 3; i++) { const x = 180 + (rnd() - 0.5) * R * 1.3, l = R + 30 + rnd() * 90, w = 4 + 4 * rnd(); g.lineWidth = w; g.beginPath(); g.moveTo(x, 180); g.lineTo(x, 180 + l); g.stroke(); blob(x, 180 + l, w * 0.85, 9, 0.15) }
                g.fillStyle = Theme.alpha(Qt.lighter(ink, 1.5), 0.55); g.beginPath(); g.ellipse(180 - R * 0.5, 180 - R * 0.55, R * 0.36, R * 0.17); g.fill();
            }
            scale: 0.2
            Component.onCompleted: { scale = 1; dry.start() }
            Behavior on scale { NumberAnimation { duration: Theme.ms(260); easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Timer { id: dry; interval: 45000; onTriggered: c.opacity = 0 }
            Behavior on opacity { NumberAnimation { duration: 6000 } }
            onOpacityChanged: if (opacity === 0) Qt.callLater(() => blots.remove(c.index))
        }
    }
}
