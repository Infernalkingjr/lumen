import QtQuick
import Quickshell
import ".."

// A small steam train along the top of the dock, out of one tunnel and into the other. Nothing is drawn or running in between
Item {
    id: d
    property bool free: true         // the dock is out
    readonly property int every: Extras.opt("docktrain", "every")
    property bool on: false
    property bool west: false        // which way it goes
    readonly property real long: 178
    property real time: 0
    height: 30
    function go() { if (on || !free || width < 150 || Game.on || Sys.locked || LowPower.on || Theme.ms(100) === 0) return; west = !west; on = true; ride.restart() }
    SystemClock { precision: SystemClock.Minutes; onDateChanged: if ((date.getHours() * 60 + date.getMinutes()) % d.every === 0) d.go() }
    SequentialAnimation {
        id: ride
        NumberAnimation { target: d; property: "up"; from: 0; to: 1; duration: 420; easing.type: Easing.OutBack }
        NumberAnimation { target: d; property: "time"; from: 0; to: 1; duration: (d.width + d.long) * 17 }
        NumberAnimation { target: d; property: "up"; to: 0; duration: 320; easing.type: Easing.InCubic }
        onFinished: d.on = false
    }
    property real up: 0
    Loader {
        anchors.fill: parent; active: d.on
        sourceComponent: Item {
            id: all
            readonly property real inset: 16
            readonly property real head: d.time * (d.width - 2 * inset - 24 + d.long)      // how far the nose is
            // the rails, as long as the tunnels are up
            Rectangle { x: all.inset; anchors.bottom: parent.bottom; width: parent.width - 2 * all.inset; height: 1.5; color: Theme.subtext; opacity: d.up * 0.7 }
            Item {
                anchors { fill: parent; leftMargin: all.inset + 12; rightMargin: all.inset + 12 } clip: true
                transform: Scale { origin.x: (d.width - 2 * all.inset - 24) / 2; xScale: d.west ? -1 : 1 }
                Repeater {
                    model: 9
                    Rectangle {      // steam
                        required property int index
                        readonly property real age: ((d.time * (d.width + d.long) / 34 + index / 9 * 4) % 4) / 4
                        readonly property real born: all.head - 12 - age * 60
                        visible: born > -10 && born < parent.width - 12; x: born - width / 2; y: 8 - age * 9 - height / 2 + Math.sin(index * 9) * 1.5; width: 3 + age * 9; height: width; radius: width / 2; color: Theme.text; opacity: 0.5 * (1 - age)
                    }
                }
                Canvas {
                    x: all.head - d.long; y: parent.height - 21; width: d.long; height: 21
                    onPaint: {
                        const c = getContext("2d"), ink = Theme.accent, dark = Theme.mix(Theme.bg, Theme.text, 0.18), lit = Theme.yellow; c.reset();
                        const box = (x, y, w, h, r, f) => { c.fillStyle = f; c.beginPath(); c.roundedRect(x, y, w, h, r, r); c.fill() };
                        for (let i = 0; i < 3; i++) { const x = 1 + i * 36, f = [Theme.accent2, Theme.green, Theme.red][i]; box(x, 5, 33, 12, 2.5, f); box(x - 0.5, 4, 34, 2.6, 1.3, dark); for (let k = 0; k < 4; k++) box(x + 3 + k * 7.4, 8.2, 5, 4.4, 1, lit); c.fillStyle = dark; c.fillRect(x + 33, 14, 3, 1.4) }
                        const e = 110; box(e, 7, 21, 10, 2, dark); box(e + 2, 4.5, 17, 4, 2, "#2a2622"); c.fillStyle = dark; c.fillRect(e + 21, 14, 3, 1.4);
                        const f = e + 24; box(f, 1.5, 14, 15.5, 2, ink); box(f - 1.2, 0.4, 16.6, 2.6, 1.3, dark); box(f + 3.4, 5, 7, 5, 1, lit); box(f + 12, 6, 25, 9.6, 4.4, ink); c.fillStyle = dark; for (const q of [18, 25]) c.fillRect(f + q, 6, 1.4, 9.6); box(f + 29, 1.4, 4.4, 5.6, 0.8, dark); box(f + 28, 0.4, 6.4, 2, 1, dark); box(f + 20.4, 3.6, 4, 3.4, 2, Theme.yellow); box(f + 36, 9, 2.4, 3.4, 1, lit);
                        c.fillStyle = dark; c.beginPath(); c.moveTo(f + 36, 15); c.lineTo(f + 43, 20); c.lineTo(f + 34, 20); c.closePath(); c.fill(); c.fillRect(f, 15.4, 37, 1.8);
                    }
                }
                Repeater {       // wheels that turn
                    model: [6, 27, 42, 63, 78, 99, 115, 126, 139, 148, 157, 166]
                    Rectangle { required property real modelData; required property int index; readonly property real s: index > 7 && index < 11 ? 8 : 6; x: all.head - d.long + modelData - s / 2; y: parent.height - s - 1; width: s; height: s; radius: s / 2; color: Theme.mix(Theme.bg, Theme.text, 0.3); border.width: 1; border.color: Theme.mix(Theme.bg, Theme.text, 0.65); rotation: all.head / s * 115; Rectangle { anchors.centerIn: parent; width: parent.width - 2; height: 1; color: Theme.mix(Theme.bg, Theme.text, 0.75) } }
                }
            }
            Repeater {           // the two tunnels
                model: 2
                Canvas {
                    required property int index
                    x: index ? parent.width - all.inset - width + 12 : all.inset - 12; anchors.bottom: parent.bottom; width: 36; height: 28; transformOrigin: Item.Bottom
                    transform: [Scale { origin.x: 18; xScale: index ? -1 : 1 }, Translate { y: (1 - d.up) * 30 }]
                    opacity: Math.min(1, d.up * 1.5)
                    onPaint: { const c = getContext("2d"), g = Theme.mix(Theme.green, Theme.bg, 0.45), s = Theme.mix(Theme.bg, Theme.text, 0.42); c.reset(); c.fillStyle = g; c.beginPath(); c.moveTo(0, 28); c.bezierCurveTo(3, 12, 10, 1, 19, 1); c.bezierCurveTo(27, 1, 29, 4, 29, 6); c.lineTo(29, 28); c.closePath(); c.fill(); c.fillStyle = Theme.mix(Theme.green, Theme.bg, 0.28); c.beginPath(); c.ellipse(9, 5, 9, 5); c.fill(); c.fillStyle = s; c.beginPath(); c.moveTo(24, 28); c.lineTo(24, 10); c.quadraticCurveTo(24, 3.4, 29, 3.4); c.lineTo(31, 3.4); c.lineTo(31, 28); c.closePath(); c.fill() }
                }
            }
        }
    }
}
