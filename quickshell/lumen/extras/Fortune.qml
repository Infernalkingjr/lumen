import QtQuick
import QtQuick.Effects
import Quickshell
import "fortunes.js" as Lines
import ".."

Item {
    id: f
    readonly property int today: Math.floor(Date.UTC(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()) / 86400000)
    property int opened: -1
    readonly property bool open: opened === today
    property real apart: open ? 1 : 0
    Behavior on apart { NumberAnimation { duration: Theme.ms(520); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    implicitWidth: 300; implicitHeight: 170
    Kept { id: kept; name: "fortune"; onRead: t => { const d = JSON.parse(t); if (Number.isInteger(d)) f.opened = d } }
    Rectangle {        // the slip
        anchors.horizontalCenter: parent.horizontalCenter; y: 112; width: (f.width - 24) * Math.max(0, Math.min(1, f.apart * 1.25 - 0.25)); height: 46; color: "#fbf7ec"; clip: true; visible: width > 2; rotation: -1; antialiasing: true
        Text { anchors.centerIn: parent; width: f.width - 48; text: Lines.of(f.today); color: "#46372a"; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium }
    }
    Item {
        id: cookie
        width: parent.width; height: 116; scale: tap.pressed && !f.open ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Theme.ms(110) } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.4; shadowBlur: 0.7; shadowVerticalOffset: 4 }
        Repeater {
            model: 2
            Canvas {
                id: half
                required property int index
                x: 80 + (index ? 1 : -1) * f.apart * 44; y: 8 + f.apart * 2; width: 140; height: 104; rotation: (index ? 1 : -1) * f.apart * 17
                onPaint: {
                    const c = getContext("2d"); c.reset(); if (index) { c.translate(140, 0); c.scale(-1, 1) }
                    // half a folded cookie: a fat moon with a pinch in the middle, and a ragged break
                    const edge = [[70, 12], [66, 20], [73, 28], [67, 37], [72, 46], [68, 56], [71, 63]];
                    const g = c.createRadialGradient(44, 26, 6, 52, 50, 74); g.addColorStop(0, "#f6cf8a"); g.addColorStop(0.55, "#e2a552"); g.addColorStop(1, "#b26f29");
                    c.fillStyle = g; c.beginPath(); c.moveTo(70, 12); c.bezierCurveTo(40, 6, 12, 22, 5, 54); c.bezierCurveTo(1, 74, 6, 92, 20, 95); c.bezierCurveTo(37, 98, 50, 84, 58, 70); c.quadraticCurveTo(63, 62, 71, 63); for (const e of edge.slice().reverse()) c.lineTo(e[0], e[1]); c.closePath(); c.fill();
                    c.strokeStyle = "rgba(122,66,16,0.5)"; c.lineWidth = 1.6; c.beginPath(); c.moveTo(70, 40); c.bezierCurveTo(50, 40, 27, 54, 15, 84); c.stroke();
                    c.strokeStyle = "rgba(255,238,196,0.6)"; c.lineWidth = 3; c.lineCap = "round"; c.beginPath(); c.moveTo(58, 17); c.bezierCurveTo(38, 17, 20, 30, 13, 50); c.stroke();
                    c.fillStyle = "rgba(140,80,25,0.35)"; for (const [x, y] of [[36, 34], [50, 27], [24, 58], [44, 58], [28, 78], [56, 52]]) { c.beginPath(); c.arc(x, y, 1.1, 0, 6.2832); c.fill() }
                    if (f.open) { c.strokeStyle = "#fbe6bd"; c.lineWidth = 2.6; c.lineCap = "butt"; c.beginPath(); edge.forEach((e, i) => i ? c.lineTo(e[0], e[1]) : c.moveTo(e[0], e[1])); c.stroke() }
                }
                Connections { target: f; function onOpenChanged() { half.requestPaint() } }
            }
        }
        MouseArea { id: tap; x: 78; width: 144; height: 108; enabled: !f.open; cursorShape: Qt.PointingHandCursor; onClicked: { f.opened = f.today; kept.keep(f.today) } }
    }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
