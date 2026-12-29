import QtQuick
import QtQuick.Effects
import Quickshell
import "sky.js" as Sky
import ".."

// A clock with hands. The face is drawn once, only the hands turn
Item {
    id: d
    readonly property string face: Extras.opt("dial", "face")
    readonly property real size: 220
    readonly property bool live: !Desktop.covered && !LowPower.on && face !== "bare" && face !== "moon"
    readonly property real sec: clock.date.getSeconds()
    readonly property real min: clock.date.getMinutes()
    readonly property real hour: clock.date.getHours() % 12 + min / 60
    readonly property string sans: Theme.big
    implicitWidth: size + 20; implicitHeight: size + 20
    readonly property var moon: Sky.moon(Sky.days(clock.date.getTime()))
    Canvas {
        id: plate
        x: 10; y: 10; width: d.size; height: d.size
        readonly property string key: [d.face, Theme.bg, Theme.text, Theme.accent, d.sans, clock.date.getDate(), d.face === "moon" ? clock.date.getHours() : 0].join()
        onKeyChanged: requestPaint()
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.42; shadowBlur: 0.8; shadowVerticalOffset: 5 }
        onPaint: {
            const c = getContext("2d"), R = d.size / 2; c.reset(); c.translate(R, R); c.textAlign = "center"; c.textBaseline = "middle";
            const disc = (r, f) => { c.fillStyle = f; c.beginPath(); c.arc(0, 0, r, 0, 6.2832); c.fill() }, lin = (r, a, b) => { const g = c.createLinearGradient(-r * 0.6, -r, r * 0.6, r); g.addColorStop(0, a); g.addColorStop(1, b); return g };
            const mark = (deg, r0, r1, w, col) => { c.save(); c.rotate(deg * Math.PI / 180); c.fillStyle = col; c.fillRect(-w / 2, -r1, w, r1 - r0); c.restore() }, word = (t, x, y, px, col, w) => { c.fillStyle = col; c.font = (w ?? 600) + " " + px + "px '" + d.sans + "'"; c.fillText(t, x, y) };
            if (d.face === "station") {
                disc(R, lin(R, "#d9dce0", "#777d85")); disc(R - 5, lin(R, "#8b9199", "#e3e6e9")); disc(R - 8, "#fbfbf9");
                for (let i = 0; i < 60; i++) if (i % 5) mark(i * 6, R - 21, R - 14, 2.6, "#17181b"); else mark(i * 6, R - 38, R - 14, 7, "#17181b");
            } else if (d.face === "diver") {
                disc(R, lin(R, "#c9cfd6", "#4d545d")); disc(R - 3, lin(R, "#0d2540", "#091a2e"));
                for (let i = 0; i < 60; i++) if (i % 5) mark(i * 6, R - 13, R - 7, 1.4, "#cfe0ee"); else if (i % 15) mark(i * 6, R - 17, R - 7, 3, "#e8f1f7");
                for (const [a, t] of [[90, "15"], [180, "30"], [270, "45"]]) { c.save(); c.rotate(a * Math.PI / 180); word(t, 0, -R + 13, 13, "#e8f1f7", 700); c.restore() }
                c.fillStyle = "#e9fbe8"; c.beginPath(); c.moveTo(-7, -R + 6); c.lineTo(7, -R + 6); c.lineTo(0, -R + 18); c.closePath(); c.fill();
                disc(R - 24, lin(R, "#a9b1ba", "#565d66")); const g = c.createRadialGradient(0, -20, 10, 0, 0, R - 26); g.addColorStop(0, "#1b4a78"); g.addColorStop(1, "#0a1d33"); disc(R - 26, g);
                for (let i = 0; i < 60; i++) mark(i * 6, R - 34, R - 30, i % 5 ? 1 : 2, "#a9c4da");
                for (let i = 0; i < 12; i++) { c.save(); c.rotate(i * Math.PI / 6); c.fillStyle = "#dff8dd"; c.strokeStyle = "#c2cad2"; c.lineWidth = 1.4; c.beginPath(); if (!i) { c.moveTo(-9, -R + 38); c.lineTo(9, -R + 38); c.lineTo(0, -R + 57); c.closePath() } else if (i % 3) c.arc(0, -R + 45, 5.6, 0, 6.2832); else c.rect(-3.8, -R + 38, 7.6, 17); c.fill(); c.stroke(); c.restore() }
                c.fillStyle = "#f4f6f7"; c.fillRect(R - 74, -8, 19, 16); word(clock.date.getDate(), R - 64.5, 1, 12, "#14171b", 700);
            } else if (d.face === "moon") {
                disc(R, lin(R, "#e8d3a2", "#8a6b35")); disc(R - 4, lin(R, "#a5834a", "#f0dfb6")); disc(R - 7, lin(R, "#f7f2e4", "#ece3cd"));
                c.strokeStyle = "#b9a679"; c.lineWidth = 1; for (const r of [R - 12, R - 19]) { c.beginPath(); c.arc(0, 0, r, 0, 6.2832); c.stroke() }
                for (let i = 0; i < 60; i++) mark(i * 6, R - 19, R - 12, i % 5 ? 0.8 : 2.4, "#4a3b22");
                ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"].forEach((t, i) => { if (i === 6) return; c.save(); c.rotate(i * Math.PI / 6); c.translate(0, -R + 33); if (i > 3 && i < 9) c.rotate(Math.PI); c.fillStyle = "#33291a"; c.font = "600 18px 'Noto Serif', serif"; c.fillText(t, 0, 0); c.restore() });
                // the moon as it is tonight
                c.save(); c.translate(0, 44); disc(25, "#8a6b35"); disc(23.5, "#17233f"); for (const [x, y, s] of [[-15, -9, 1], [14, -13, 1.2], [17, 6, 0.8], [-17, 8, 0.9], [-6, 18, 0.8], [8, 17, 1]]) { c.fillStyle = "#e9d9a8"; c.beginPath(); c.arc(x, y, s, 0, 6.2832); c.fill() }
                disc(12, "#2b3a5c"); const lit = d.moon.lit, s = d.moon.age < 180 ? 1 : -1; c.fillStyle = "#f3dfa4"; c.beginPath(); for (let a = -90; a <= 90; a += 6) c.lineTo(s * 12 * Math.cos(a * Math.PI / 180), 12 * Math.sin(a * Math.PI / 180)); for (let a = 90; a >= -90; a -= 6) c.lineTo(s * 12 * (1 - 2 * lit) * Math.cos(a * Math.PI / 180), 12 * Math.sin(a * Math.PI / 180)); c.closePath(); c.fill(); c.restore();
            } else {
                disc(R, Theme.alpha(Theme.bg, 0.8)); for (let i = 0; i < 12; i++) mark(i * 30, R - (i % 3 ? 20 : 28), R - 12, i % 3 ? 2 : 3.5, i ? Theme.alpha(Theme.text, i % 3 ? 0.45 : 0.9) : Theme.accent);
            }
        }
    }
    component Hand: Item {
        property real turn; property real len; property real tail: 0; property real wide: 6; property color ink; property real tip: wide
        anchors.centerIn: plate; width: d.size; height: d.size; rotation: turn
        layer.enabled: true; layer.samples: 4
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.3; shadowBlur: 0.2; shadowVerticalOffset: 2 }
        Rectangle { x: d.size / 2 - width / 2; y: d.size / 2 - parent.len; width: parent.wide; height: parent.len + parent.tail; radius: d.face === "station" ? 0 : width / 2; color: parent.ink; antialiasing: true; default property alias inside: self.data; Item { id: self; anchors.fill: parent } }
    }
    readonly property color dark: face === "bare" ? Theme.text : face === "moon" ? "#1d2740" : face === "diver" ? "#eef2f5" : "#17181b"
    Hand { turn: d.hour * 30; len: d.face === "diver" ? 48 : 56; tail: d.face === "station" ? 20 : 0; wide: ({ station: 11, diver: 9, bare: 5, moon: 5 })[d.face]; ink: d.dark
           Rectangle { visible: d.face === "diver"; x: 107; y: 68; width: 6; height: 30; radius: 3; color: "#d6f7d2" } }
    Hand { turn: d.min * 6; len: ({ station: 94, diver: 74, bare: 82, moon: 82 })[d.face]; tail: d.face === "station" ? 22 : 0; wide: ({ station: 8.5, diver: 7, bare: 3.5, moon: 3.6 })[d.face]; ink: d.dark
           Rectangle { visible: d.face === "diver"; x: 107.8; y: 41; width: 4.4; height: 54; radius: 2.2; color: "#d6f7d2" } }
    Hand {
        visible: d.live; turn: d.sec * 6; len: d.face === "station" ? 62 : 78; tail: 24; wide: d.face === "station" ? 3 : 1.6; ink: d.face === "station" ? "#d8232a" : "#f0803c"
        Behavior on turn { enabled: d.sec !== 0; NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutBack; easing.overshoot: 2 } }
        Rectangle { visible: d.face === "station"; x: 110 - 9; y: 110 - 76; width: 18; height: 18; radius: 9; color: "#d8232a" }
    }
    Rectangle { anchors.centerIn: plate; width: d.face === "bare" ? 9 : 11; height: width; radius: width / 2; color: d.face === "station" ? "#d8232a" : d.face === "bare" ? Theme.accent : d.dark; visible: true }
    SystemClock { id: clock; precision: d.live ? SystemClock.Seconds : SystemClock.Minutes }
}
