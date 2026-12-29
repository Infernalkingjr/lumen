import QtQuick
import QtQuick.Effects
import Quickshell
import ".."

// A plant that grows with your focus time. Twelve hours of it is a full one, with flowers on it from eight
Item {
    id: p
    property real minutes: 0
    property real since: 0
    readonly property real grown: Math.min(1, Math.sqrt(minutes / 720))
    readonly property bool busy: Focus.quiet
    implicitWidth: 190; implicitHeight: 262
    Kept { id: kept; name: "plant"; onRead: t => { const m = JSON.parse(t); if (Number.isFinite(m) && m >= 0) p.minutes = m } }
    function count() { if (!since) return; const m = (Date.now() - since) / 60000; since = busy ? Date.now() : 0; if (m > 0.05 && m < 3) { minutes += m; kept.keep(Math.round(minutes * 100) / 100) } }     // longer than that means it was asleep
    onBusyChanged: { count(); if (busy) since = Date.now() }
    Component.onCompleted: if (busy) since = Date.now()
    Timer { interval: 60000; repeat: true; running: p.busy; onTriggered: p.count() }
    Canvas {
        id: cv
        width: 190; height: 238
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.38; shadowBlur: 0.7; shadowVerticalOffset: 4 }
        readonly property int step: Math.round(p.grown * 150)
        onStepChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), g = p.grown; c.reset(); let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
            const leaf = (x, y, turn, l, f, vein) => { if (l < 1) return; c.save(); c.translate(x, y); c.rotate(turn); c.fillStyle = f; c.beginPath(); c.moveTo(0, 0); c.bezierCurveTo(l * 0.25, -l * 0.42, l * 0.75, -l * 0.36, l, 0); c.bezierCurveTo(l * 0.75, l * 0.3, l * 0.25, l * 0.34, 0, 0); c.fill(); c.strokeStyle = vein; c.lineWidth = Math.max(0.6, l * 0.025); c.beginPath(); c.moveTo(l * 0.04, 0); c.quadraticCurveTo(l * 0.5, -l * 0.05, l * 0.92, 0); c.stroke(); c.restore() };
            const dark = ["#2f6b3f", "#37784a", "#2a6147"], mid = ["#4c9557", "#5aa562", "#438c5a"];
            // stems come one after another, each bends out and gets its leaves on the way
            const stems = [[0, 0, 150], [-1, 0.16, 126], [1, 0.26, 132], [-0.5, 0.42, 146], [0.55, 0.52, 118], [-1.5, 0.62, 92], [1.55, 0.7, 96]];
            for (const [lean, from, tall] of stems.slice().reverse()) {
                const k = Math.max(0, Math.min(1, (g - from) / (1 - from) * 1.15)), h = (from ? 0 : 12) + k * (tall - (from ? 0 : 12)); if (k <= 0 && from) continue;
                const at = t => [95 + lean * 5 + lean * 34 * t * t * (h / tall), 176 - h * t * (1 - 0.1 * Math.abs(lean) * t)]; c.strokeStyle = "#3e7a45"; c.lineCap = "round"; c.lineWidth = 1.6 + 2.2 * k; c.beginPath(); for (let i = 0; i <= 14; i++) { const q = at(i / 14); i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1]) } c.stroke();
                const n = Math.max(1, Math.round(h / 21)); for (let i = 1; i <= n; i++) { const t = i / n, q = at(t), l = Math.min(1, (h * (1 - t) + 14) / 40) * (20 + 15 * Math.min(1, h / 90)), d = i % 2 ? 1 : -1, r = rnd(); if (i === n) { leaf(q[0], q[1], -Math.PI / 2 + lean * 0.35 - 0.42, l * 0.8, mid[i % 3], "#2f6b3f"); leaf(q[0], q[1], -Math.PI / 2 + lean * 0.35 + 0.42, l * 0.8, dark[i % 3], "#5aa562") } else leaf(q[0], q[1], d > 0 ? -0.35 - r * 0.45 : Math.PI + 0.35 + r * 0.45, l, (d > 0 ? mid : dark)[i % 3], d > 0 ? "#2f6b3f" : "#5aa562") }
                const fl = Math.min(1, Math.max(0, (g - 0.81) / 0.15) * (1.3 - from)); if (fl > 0.05) { const q = at(1), r = 6.4 * fl; for (let i = 0; i < 6; i++) { const a = i * 1.0472 + lean; c.fillStyle = i % 2 ? "#ffd7c9" : "#fff1ea"; c.save(); c.translate(q[0], q[1] - 6 * fl); c.rotate(a); c.beginPath(); c.ellipse(r * 0.25, -r * 0.42, r * 1.25, r * 0.84); c.fill(); c.restore() } c.fillStyle = "#e9a23b"; c.beginPath(); c.arc(q[0], q[1] - 6 * fl, r * 0.42, 0, 6.2832); c.fill() }
            }
            // the pot
            c.fillStyle = "#3b2a20"; c.beginPath(); c.ellipse(57, 168, 76, 15); c.fill();
            const pot = c.createLinearGradient(52, 0, 138, 0); pot.addColorStop(0, "#c8714a"); pot.addColorStop(0.35, "#d98660"); pot.addColorStop(1, "#8f4629"); c.fillStyle = pot; c.beginPath(); c.moveTo(58, 186); c.lineTo(66, 228); c.quadraticCurveTo(67, 233, 74, 233); c.lineTo(116, 233); c.quadraticCurveTo(123, 233, 124, 228); c.lineTo(132, 186); c.closePath(); c.fill();
            c.fillStyle = "rgba(60,20,5,0.28)"; c.beginPath(); c.moveTo(58, 186); c.lineTo(132, 186); c.lineTo(130.8, 192); c.lineTo(59.2, 192); c.closePath(); c.fill();
            c.fillStyle = pot; c.beginPath(); c.moveTo(53, 175); c.quadraticCurveTo(95, 187, 137, 175); c.lineTo(136, 184); c.quadraticCurveTo(135, 188, 131, 188); c.lineTo(59, 188); c.quadraticCurveTo(55, 188, 54, 184); c.closePath(); c.fill();
        }
    }
    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: words.implicitWidth + 22; height: 22; radius: Theme.r(11); color: Theme.alpha(Theme.bg, 0.72)
        Label { id: words; anchors.centerIn: parent; font.pixelSize: 11; color: p.busy ? Theme.accent : Theme.text; text: { const m = Math.floor(p.minutes); return m < 1 ? "Start a focus timer" : (m >= 60 ? Math.floor(m / 60) + " h " : "") + (m % 60 || m < 60 ? m % 60 + " min " : "") + "of focus" } }
    }
}
