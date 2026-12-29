import QtQuick
import Quickshell
import ".."

// What hangs from the island (or stands on it, when it's at the bottom) at this time of the year. Short, so it stays off your windows
Item {
    id: s
    property var win
    property Item island
    readonly property string kind: {
        const p = Extras.opt("season", "what"); if (p !== "date") return p;
        const m = clock.date.getMonth() + 1, d = clock.date.getDate();
        return (m === 10 && d >= 18) || (m === 11 && d === 1) ? "halloween" : m === 12 || m <= 2 ? "winter" : m <= 5 ? "spring" : m <= 8 ? "summer" : "autumn";
    }
    readonly property bool up: win.bottom
    opacity: island.small ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
    Canvas {
        id: cv
        readonly property real cr: Math.min(s.island.radius, 18)
        x: s.island.x; width: s.island.width; height: 26
        y: s.up ? s.win.height - s.win.away - s.island.bodyHeight - height + 1 : s.win.away + s.island.bodyHeight - 1
        readonly property string key: [s.kind, Math.round(width), s.up, cr, Theme.accent, Theme.ground].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), W = width; c.reset(); if (W < 40) return;
            let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, a = cr * 0.75, b = W - cr * 0.75;
            const path = (d, f) => { c.fillStyle = f; c.beginPath(); c.path = d; c.fill() }, oval = (x, y, rx, ry, turn, f) => { c.save(); c.translate(x, y); c.rotate(turn); c.fillStyle = f; c.beginPath(); c.ellipse(-rx, -ry, 2 * rx, 2 * ry); c.fill(); c.restore() };
            // standing on it: the same things, the other way up
            if (s.up && s.kind !== "winter" && s.kind !== "halloween") { c.translate(0, height); c.scale(1, -1) }
            if (s.kind === "winter" && s.up) {
                const g = c.createLinearGradient(0, 12, 0, 26); g.addColorStop(0, "#ffffff"); g.addColorStop(1, "#cfdcec"); c.fillStyle = g; c.beginPath(); c.moveTo(a - 8, 26); let x = a - 8; c.lineTo(x, 23);
                while (x < b + 6) { const w = 12 + rnd() * 22, h = 5 + rnd() * 6; c.quadraticCurveTo(x + w * 0.1, 22 - h, x + w / 2, 22 - h); c.quadraticCurveTo(x + w * 0.9, 22 - h, x + w, 22); x += w } c.lineTo(x, 26); c.closePath(); c.fill();
            } else if (s.kind === "winter") {
                c.fillStyle = "rgba(236,244,253,0.95)"; c.beginPath(); c.moveTo(a, 0); for (let x = a; x <= b; x += 6) c.lineTo(x, 1.6 + 1.5 * rnd() * Math.min(1, (x - a) / 12, (b - x) / 12)); c.lineTo(b, 0); c.closePath(); c.fill();
                for (let x = a + 6; x < b - 6; x += 5 + rnd() * 11) { const h = 6 + rnd() * rnd() * 20, w = 1.8 + h * 0.14, g = c.createLinearGradient(0, 0, 0, h); g.addColorStop(0, "rgba(240,247,255,0.95)"); g.addColorStop(0.5, "rgba(190,217,242,0.82)"); g.addColorStop(1, "rgba(222,238,252,0.5)"); path(`M${x - w} 0 C${x - w * 0.6} ${h * 0.4} ${x - 0.7} ${h * 0.7} ${x} ${h} C${x + 0.6} ${h * 0.7} ${x + w * 0.5} ${h * 0.4} ${x + w} 0 Z`, g); path(`M${x - w * 0.35} 1 L${x - w * 0.1} ${h * 0.6} L${x + 0.1} ${h * 0.6} L${x} 1 Z`, "rgba(255,255,255,0.75)") }
            } else if (s.kind === "summer") {
                const inks = [Theme.accent, Theme.yellow, Theme.red, Theme.green, Theme.cyan], n = Math.max(2, Math.round((b - a) / 74)), w = (b - a) / n; let k = 0;
                for (let i = 0; i < n; i++) { const x0 = a + i * w, y = t => 1 + 7 * 4 * t * (1 - t); for (let j = 0; j < 5; j++) { const t = (j + 0.12) / 5, u = (j + 0.88) / 5, m = (t + u) / 2; path(`M${x0 + t * w} ${y(t)} L${x0 + u * w} ${y(u)} L${x0 + m * w} ${y(m) + 12} Z`, inks[k++ % 5]) } c.strokeStyle = Theme.subtext; c.lineWidth = 1.2; c.beginPath(); c.moveTo(x0, 1); c.quadraticCurveTo(x0 + w / 2, 15, x0 + w, 1); c.stroke() }
            } else if (s.kind === "spring") {
                const y = x => 3 + 2.6 * Math.sin(x * 0.075) + 1.4 * Math.sin(x * 0.19); c.strokeStyle = "#4e7d43"; c.lineWidth = 1.7; c.beginPath(); for (let x = a; x <= b; x += 4) c.lineTo(x, y(x)); c.stroke();
                for (let x = a + 3; x < b - 2; x += 8 + rnd() * 5) { const d = rnd() < 0.5 ? 1 : -1, t = 0.5 + rnd() * 0.7; oval(x + 3 * d, y(x) + 4, 4.4, 1.9, d * t + (d < 0 ? Math.PI : 0), rnd() < 0.5 ? "#5f9a4d" : "#7ab861") }
                for (let x = a + 14; x < b - 8; x += 24 + rnd() * 22) { const v = rnd(), yy = y(x) + 4 + rnd() * 5, r = 2.5 + rnd() * 0.9; for (let i = 0; i < 5; i++) { const q = i * 1.2566 + v; oval(x + Math.cos(q) * r, yy + Math.sin(q) * r, r * 0.86, r * 0.86, 0, v < 0.6 ? "#ffc2d6" : "#fff4f7") } oval(x, yy, r * 0.55, r * 0.55, 0, "#f4b63c") }
            } else if (s.kind === "autumn") {
                const inks = ["#d9622b", "#e8a13a", "#b23c2a", "#c98a2e", "#8f5a2c"], y = x => 2 + 1.8 * Math.sin(x * 0.06); c.strokeStyle = "#6b4a2f"; c.lineWidth = 1.5; c.beginPath(); for (let x = a; x <= b; x += 4) c.lineTo(x, y(x)); c.stroke();
                for (let x = a + 5; x < b - 4; x += 9 + rnd() * 9) { const h = 7 + rnd() * 5, t = (rnd() - 0.5) * 1.2, f = inks[Math.floor(rnd() * 5)]; c.save(); c.translate(x, y(x)); c.rotate(t); c.strokeStyle = f; c.lineWidth = 1; c.beginPath(); c.moveTo(0, 0); c.lineTo(0, 5); c.stroke(); path(`M0 3 C${-h * 0.55} ${h * 0.5} ${-h * 0.42} ${h * 0.95} 0 ${h + 5} C${h * 0.42} ${h * 0.95} ${h * 0.55} ${h * 0.5} 0 3 Z`, f); c.strokeStyle = "rgba(60,25,10,0.45)"; c.beginPath(); c.moveTo(0, 4); c.lineTo(0, h + 3); c.moveTo(0, h * 0.6 + 2); c.lineTo(h * 0.24, h * 0.4 + 2); c.moveTo(0, h * 0.6 + 2); c.lineTo(-h * 0.24, h * 0.4 + 2); c.stroke(); c.restore() }
            } else {
                const pumpkin = (x, y, r) => { for (const [d, w, f] of [[-0.62, 0.55, "#d9691c"], [0.62, 0.55, "#d9691c"], [-0.3, 0.6, "#ee7f24"], [0.3, 0.6, "#ee7f24"], [0, 0.55, "#f7933a"]]) oval(x + d * r, y, w * r, r * 0.86, 0, f); path(`M${x - 1.4} ${y - r * 0.75} L${x - 0.6} ${y - r * 1.25} L${x + 2} ${y - r * 1.2} L${x + 1.5} ${y - r * 0.75} Z`, "#5d7a35"); c.fillStyle = "#2a1408"; for (const d of [-1, 1]) path(`M${x + d * r * 0.42 - r * 0.2} ${y} L${x + d * r * 0.42 + r * 0.2} ${y} L${x + d * r * 0.4} ${y - r * 0.36} Z`, "#2a1408"); path(`M${x - r * 0.62} ${y + r * 0.2} L${x - r * 0.3} ${y + r * 0.34} L${x} ${y + r * 0.22} L${x + r * 0.3} ${y + r * 0.34} L${x + r * 0.62} ${y + r * 0.2} C${x + r * 0.4} ${y + r * 0.72} ${x - r * 0.4} ${y + r * 0.72} ${x - r * 0.62} ${y + r * 0.2} Z`, "#2a1408") };
                if (s.up) { pumpkin(a + 16, 17, 8.5); pumpkin(a + 34, 19.5, 6); pumpkin(b - 18, 17.5, 8); return }
                // a web in the corner, and bats asleep
                c.strokeStyle = "rgba(225,228,240,0.6)"; c.lineWidth = 0.8; for (const q of [0.12, 0.5, 0.9, 1.3]) { c.beginPath(); c.moveTo(a - 4, 0); c.lineTo(a - 4 + Math.cos(q) * 30, Math.sin(q) * 22); c.stroke() } for (const r of [8, 15, 22]) { c.beginPath(); [0.12, 0.5, 0.9, 1.3].forEach((q, i, l) => { const x = a - 4 + Math.cos(q) * r * 1.25, y = Math.sin(q) * r * 0.92; if (!i) c.moveTo(x, y); else { const m = (q + l[i - 1]) / 2; c.quadraticCurveTo(a - 4 + Math.cos(m) * r * 1.08, Math.sin(m) * r * 0.78, x, y) } }); c.stroke() }
                for (let x = a + 62; x < b - 14; x += 46 + rnd() * 34) { const k = 0.8 + rnd() * 0.35; c.save(); c.translate(x, 0); c.scale(k, k); path("M-1.6 0 L-1.6 4 L-0.6 4 L-0.6 0 Z M0.6 0 L0.6 4 L1.6 4 L1.6 0 Z", "#5b4d75"); path("M0 2 C-7 3 -7.5 10 -4.5 15 C-3.5 13.5 -2 13.5 -1 15.5 L0 14 L1 15.5 C2 13.5 3.5 13.5 4.5 15 C7.5 10 7 3 0 2 Z", "#7d6d9c"); oval(0, 14.5, 2.9, 2.7, 0, "#5b4d75"); path("M-2.8 15 L-2.9 19.4 L-0.7 17 Z M2.8 15 L2.9 19.4 L0.7 17 Z", "#5b4d75"); oval(-1.1, 14.8, 0.6, 0.6, 0, "#f6c453"); oval(1.1, 14.8, 0.6, 0.6, 0, "#f6c453"); c.restore() }
                c.strokeStyle = "rgba(225,228,240,0.55)"; c.lineWidth = 0.8; c.beginPath(); c.moveTo(b - 8, 0); c.lineTo(b - 8, 14); c.stroke(); oval(b - 8, 17, 3.2, 3.6, 0, "#3d3650"); oval(b - 8, 20.4, 1.8, 1.7, 0, "#3d3650"); c.strokeStyle = "#3d3650"; c.lineWidth = 0.9; for (const d of [-1, 1]) for (const q of [-0.5, -0.1, 0.35, 0.7]) { c.beginPath(); c.moveTo(b - 8, 17.5); c.quadraticCurveTo(b - 8 + d * 4.6, 16 + q * 6, b - 8 + d * 6.4, 19 + q * 6); c.stroke() }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
