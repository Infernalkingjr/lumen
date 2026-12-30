import QtQuick
import ".."

// A jar with plants in it. It's painted once, and grows a bit every day for the first month. Click the jar to give it water:
// the glass mists up and clears again. A snail lives in there
Item {
    id: t
    property var win
    readonly property int level: 1
    readonly property real u: height / 1080          // everything is measured on a 1080 high screen
    property real born: 0
    property int days: 0
    readonly property real grown: Math.min(1, 0.45 + days / 30 * 0.55)
    property real wet: 0
    function count() { if (born) days = Math.max(0, Math.floor((Date.now() - born) / 86400000)) }
    Kept { id: kept; name: "terrarium"; onRead: s => { const b = JSON.parse(s)?.born; if (typeof b === "number" && b > 1.7e12 && b <= Date.now() + 86400000) { t.born = b; t.count() } } }
    Timer { interval: 1500; running: true; onTriggered: if (!t.born) { t.born = Date.now(); kept.keep({ born: t.born }) } }
    Timer { interval: 3600000; repeat: true; running: true; onTriggered: t.count() }
    Component.onCompleted: win.whole++
    Component.onDestruction: if (win) win.whole--

    Canvas {
        id: scene
        anchors.fill: parent
        readonly property string key: [width, height, t.grown].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset(); if (width < 10) return;
            const W = width / t.u, H = 1080, cx = W / 2; g.scale(t.u, t.u);
            let sd = 77; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647, ran = (a, b) => a + (b - a) * rnd();
            const lin = (x0, y0, x1, y1, s) => { const l = g.createLinearGradient(x0, y0, x1, y1); s.forEach(([p, c]) => l.addColorStop(p, c)); return l }, rad = (x, y, r0, r1, s) => { const l = g.createRadialGradient(x, y, r0, x, y, r1); s.forEach(([p, c]) => l.addColorStop(p, c)); return l };
            // the wall, with the light of a window on it
            g.fillStyle = lin(0, 0, W, H, [[0, "#d9d2c1"], [0.55, "#c9c1ae"], [1, "#a79e8a"]]); g.fillRect(0, 0, W, H);
            g.fillStyle = "rgba(255,248,226,0.34)"; for (let i = 0; i < 2; i++) for (let k = 0; k < 2; k++) { const x = cx - 760 + i * 235 - k * 62, y = 90 + k * 262; g.beginPath(); g.moveTo(x, y); g.lineTo(x + 212, y + 24); g.lineTo(x + 154, y + 266); g.lineTo(x - 58, y + 242); g.closePath(); g.fill() }
            // the shelf
            g.fillStyle = lin(0, 868, 0, 1080, [[0, "#9a6b43"], [0.16, "#8a5c38"], [0.2, "#5e3c23"], [1, "#4a2f1c"]]); g.fillRect(0, 868, W, 212);
            g.lineWidth = 1.4; for (let i = 0; i < 34; i++) { const y = 872 + i * 0.95; g.strokeStyle = i % 3 ? "rgba(60,34,16,0.16)" : "rgba(255,214,160,0.12)"; g.beginPath(); const x = ran(-200, W); g.moveTo(x, y); g.bezierCurveTo(x + 200, y + ran(-2, 2), x + 400, y + ran(-2, 2), x + ran(300, 900), y); g.stroke() }
            g.fillStyle = "rgba(255,225,180,0.35)"; g.fillRect(0, 868, W, 2);
            g.save(); g.translate(cx + 60, 890); g.scale(1, 0.09); g.fillStyle = rad(0, 0, 40, 470, [[0, "rgba(30,16,6,0.62)"], [0.6, "rgba(30,16,6,0.28)"], [1, "rgba(30,16,6,0)"]]); g.beginPath(); g.arc(0, 0, 470, 0, 7); g.fill(); g.restore();
            const jar = () => { g.beginPath(); g.moveTo(cx - 175, 232); g.bezierCurveTo(cx - 180, 300, cx - 372, 330, cx - 372, 520); g.lineTo(cx - 372, 790); g.bezierCurveTo(cx - 372, 866, cx - 330, 884, cx - 270, 884); g.lineTo(cx + 270, 884); g.bezierCurveTo(cx + 330, 884, cx + 372, 866, cx + 372, 790); g.lineTo(cx + 372, 520); g.bezierCurveTo(cx + 372, 330, cx + 180, 300, cx + 175, 232); g.closePath() };
            g.save(); jar(); g.clip();
            g.fillStyle = lin(0, 230, 0, 884, [[0, "rgba(214,226,210,0.5)"], [0.6, "rgba(150,176,146,0.55)"], [1, "rgba(80,100,76,0.7)"]]); g.fillRect(cx - 380, 220, 760, 670);
            // the ground: earth, coal and pebbles
            const top = x => 712 - 34 * Math.exp(-Math.pow((x + 130) / 150, 2)) - 16 * Math.exp(-Math.pow((x - 190) / 110, 2)) + 6 * Math.sin(x * 0.03);
            const layer = (f, c) => { g.fillStyle = c; g.beginPath(); g.moveTo(cx - 380, 900); for (let x = -380; x <= 380; x += 10) g.lineTo(cx + x, f(x)); g.lineTo(cx + 380, 900); g.closePath(); g.fill() };
            const frond = (x, y, a, len, bend, c, dark, n) => {
                let px = x, py = y, d = a; const st = len / n; g.lineCap = "round";
                for (let i = 0; i < n; i++) {
                    const nx = px + Math.cos(d) * st, ny = py + Math.sin(d) * st, f = i / n, w = len * 0.24 * Math.sin(Math.PI * Math.min(1, 0.18 + f * 0.86)) * (1 - f * 0.35);
                    g.strokeStyle = dark; g.lineWidth = 3 * (1 - f) + 0.8; g.beginPath(); g.moveTo(px, py); g.lineTo(nx, ny); g.stroke();
                    if (i > n * 0.12) for (const s of [-1, 1]) { const la = d + s * (1.12 - f * 0.35), ex = nx + Math.cos(la) * w, ey = ny + Math.sin(la) * w; g.fillStyle = s < 0 ? c : dark; g.beginPath(); g.moveTo(nx, ny); g.quadraticCurveTo(nx + Math.cos(la - s * 0.34) * w * 0.55, ny + Math.sin(la - s * 0.34) * w * 0.55, ex, ey); g.quadraticCurveTo(nx + Math.cos(la + s * 0.34) * w * 0.5, ny + Math.sin(la + s * 0.34) * w * 0.5, nx, ny); g.fill() }
                    px = nx; py = ny; d += bend / n * (0.4 + 1.2 * f);
                }
            };
            const fern = (x, size, n, c, dark) => { const y = top(x - cx) + 8; for (let i = 0; i < n; i++) { const f = i / (n - 1) * 2 - 1; frond(x + f * 7, y, -Math.PI / 2 + f * 0.95 + (i % 2 ? 0.05 : -0.05), size * (1 - 0.22 * Math.abs(f)) * ran(0.88, 1.08), f * 1.5 + (f === 0 ? 0.25 : 0), c, dark, 22) } };
            const G = t.grown;
            g.globalAlpha = 0.5; fern(cx + 40, 330 * G, 7, "#86a878", "#6b8d62"); fern(cx - 250, 230 * G, 5, "#86a878", "#6b8d62"); g.globalAlpha = 1;      // far ones are paler
            layer(top, lin(0, 680, 0, 800, [[0, "#4b3524"], [1, "#2f2016"]])); for (let i = 0; i < 420; i++) { const x = ran(-370, 370), y = ran(top(x) + 6, 800); g.fillStyle = ["#5c4330", "#26190f", "#6d5139"][i % 3]; g.beginPath(); g.ellipse(cx + x, y, ran(2, 6), ran(1.5, 4)); g.fill() }
            layer(x => 792 + 5 * Math.sin(x * 0.021), "#201c1a"); for (let i = 0; i < 160; i++) { g.fillStyle = i % 2 ? "#2e2927" : "#151211"; g.fillRect(cx + ran(-370, 370), ran(796, 816), ran(4, 12), ran(3, 8)) }
            layer(x => 820 + 4 * Math.sin(x * 0.034 + 1), "#8b8578"); for (let y = 886; y > 822; y -= 9) for (let x = -372; x < 372; x += ran(15, 26)) { const w = ran(17, 27), h = ran(11, 16), l = rnd(); g.fillStyle = Qt.hsla(0.1, 0.08 + 0.08 * l, 0.42 + 0.3 * l, 1); g.beginPath(); g.ellipse(cx + x, y - h / 2, w, h); g.fill(); g.fillStyle = "rgba(255,255,255,0.16)"; g.beginPath(); g.ellipse(cx + x + w * 0.2, y - h * 0.38, w * 0.4, h * 0.28); g.fill() }
            const sx = cx + 178, sy = top(178) + 16; g.fillStyle = lin(sx - 70, sy - 80, sx + 60, sy, [[0, "#a5a69c"], [0.6, "#73756d"], [1, "#4c4e48"]]); g.beginPath(); g.moveTo(sx - 84, sy); g.bezierCurveTo(sx - 88, sy - 46, sx - 52, sy - 88, sx - 6, sy - 84); g.bezierCurveTo(sx + 44, sy - 82, sx + 86, sy - 46, sx + 82, sy); g.closePath(); g.fill();
            for (let i = 0; i < 26; i++) { g.fillStyle = i % 2 ? "rgba(255,255,255,0.10)" : "rgba(0,0,0,0.12)"; g.beginPath(); g.ellipse(sx + ran(-56, 40), sy - ran(8, 60), ran(4, 16), ran(2, 6)); g.fill() }
            // moss: a lot of small tufts, darker below
            const moss = (x, w, h) => { const y = top(x) + 6; for (let i = 0; i < w * 2.6; i++) { const a = rnd() * Math.PI, r = Math.sqrt(rnd()), l = Math.sin(a) * r; g.fillStyle = Qt.hsla(0.235 + 0.05 * rnd(), 0.42 + 0.14 * rnd(), 0.17 + 0.22 * l + 0.07 * rnd(), 1); g.beginPath(); g.arc(cx + x + Math.cos(a) * w * r, y - Math.sin(a) * h * r, ran(2, 4.6), 0, 7); g.fill() } };
            fern(cx - 128, 372 * G, 9, "#5d9a4c", "#3c7336"); fern(cx + 262, 215 * G, 7, "#6aa653", "#47803b");
            moss(-262, 104, 46); moss(-60, 88, 34); moss(68, 70, 26); moss(286, 66, 30); moss(-165, 60, 30);
            // round leaves on thin stems
            const n = Math.round(6 + 9 * G); for (let i = 0; i < n; i++) { const f = i / (n - 1) * 2 - 1, bx = cx + 60 + f * 14, by = top(60) - 6, h = (92 + 74 * (1 - f * f)) * G * ran(0.82, 1.06), ex = bx + f * 74 * G, ey = by - h; g.strokeStyle = "#6c7d3f"; g.lineWidth = 2.6; g.beginPath(); g.moveTo(bx, by); g.quadraticCurveTo(bx + f * 10, by - h * 0.7, ex, ey); g.stroke();
                const r = 19 * ran(0.8, 1.15) * (0.6 + 0.4 * G); g.save(); g.translate(ex, ey); g.rotate(f * 0.7); g.fillStyle = lin(-r, -r, r, r, [[0, "#9ccb6d"], [1, "#4f8b41"]]); g.beginPath(); g.ellipse(-r, -r * 0.82, r * 2, r * 1.64); g.fill(); g.strokeStyle = "rgba(230,245,200,0.5)"; g.lineWidth = 1.2; for (const a of [-0.9, 0, 0.9]) { g.beginPath(); g.moveTo(0, r * 0.3); g.lineTo(Math.sin(a) * r * 0.8, r * 0.3 - Math.cos(a) * r); g.stroke() } g.restore() }
            // mushrooms come after a week
            if (t.days >= 7) for (const [x, h, r] of [[-40, 44, 19], [-14, 30, 14], [-66, 24, 11]]) { const y = top(x) - 18, X = cx + x; g.fillStyle = "#efe4cf"; g.beginPath(); g.moveTo(X - r * 0.22, y); g.lineTo(X - r * 0.16, y - h); g.lineTo(X + r * 0.16, y - h); g.lineTo(X + r * 0.26, y); g.fill(); g.fillStyle = lin(X - r, y - h - r, X + r, y - h, [[0, "#e08a4a"], [1, "#b2512a"]]); g.beginPath(); g.moveTo(X - r, y - h + 2); g.bezierCurveTo(X - r, y - h - r * 1.25, X + r, y - h - r * 1.25, X + r, y - h + 2); g.quadraticCurveTo(X, y - h + 6, X - r, y - h + 2); g.fill(); g.fillStyle = "rgba(255,240,220,0.85)"; for (const [a, b] of [[-0.45, 0.35], [0.1, 0.62], [0.5, 0.3]]) { g.beginPath(); g.arc(X + a * r, y - h - b * r, r * 0.12, 0, 7); g.fill() } }
            moss(-8, 48, 17); moss(166, 40, 14);
            g.restore();
            // glass: edges, light and the rim with its cork
            jar(); g.strokeStyle = "rgba(255,255,255,0.55)"; g.lineWidth = 5; g.stroke(); jar(); g.strokeStyle = "rgba(60,80,70,0.28)"; g.lineWidth = 2; g.stroke();
            g.save(); jar(); g.clip(); g.fillStyle = lin(cx - 372, 0, cx - 250, 0, [[0, "rgba(255,255,255,0.34)"], [1, "rgba(255,255,255,0)"]]); g.fillRect(cx - 380, 220, 130, 670); g.fillStyle = lin(cx + 270, 0, cx + 372, 0, [[0, "rgba(20,40,30,0)"], [1, "rgba(20,40,30,0.30)"]]); g.fillRect(cx + 270, 220, 110, 670);
            g.lineCap = "round"; g.strokeStyle = "rgba(255,255,255,0.55)"; g.lineWidth = 15; g.beginPath(); g.moveTo(cx - 326, 770); g.lineTo(cx - 326, 540); g.bezierCurveTo(cx - 324, 450, cx - 282, 404, cx - 232, 374); g.stroke(); g.lineWidth = 6; g.strokeStyle = "rgba(255,255,255,0.38)"; g.beginPath(); g.moveTo(cx + 334, 560); g.lineTo(cx + 334, 760); g.stroke(); g.restore();
            const round = (x, y, w, h, r) => { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath() };
            round(cx - 158, 128, 316, 104, 16); g.fillStyle = lin(cx - 158, 0, cx + 158, 0, [[0, "#d2a878"], [0.4, "#c3956a"], [1, "#92683f"]]); g.fill(); g.save(); g.clip(); for (let i = 0; i < 150; i++) { g.fillStyle = i % 3 ? "rgba(96,60,30,0.42)" : "rgba(255,230,190,0.3)"; g.beginPath(); g.ellipse(cx + ran(-158, 150), ran(130, 230), ran(3, 10), ran(2, 4)); g.fill() } g.restore();
            round(cx - 192, 214, 384, 30, 14); g.fillStyle = "rgba(226,238,230,0.72)"; g.fill(); g.strokeStyle = "rgba(255,255,255,0.8)"; g.lineWidth = 2.5; g.stroke(); g.fillStyle = "rgba(255,255,255,0.6)"; round(cx - 176, 220, 120, 6, 3); g.fill();
        }
    }
    // mist on the glass, after a click
    Canvas {
        id: mist
        x: t.width / 2 - 372 * t.u; y: 330 * t.u; width: 744 * t.u; height: 470 * t.u; opacity: t.wet; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.ms(t.wet > 0 ? 500 : 14000); easing.type: Easing.OutQuad } }
        onPaint: { const g = getContext("2d"); g.reset(); g.scale(t.u, t.u);
                   for (let i = 0; i < 420; i++) { const x = 30 + Math.random() * 684, y = 60 + Math.random() * 400, r = 1.4 + 4.4 * Math.random() * Math.random(); if (y < 190 && (x < 230 - y || x > 514 + y)) continue; g.fillStyle = "rgba(240,250,246,0.55)"; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); g.fillStyle = "rgba(40,70,50,0.35)"; g.beginPath(); g.arc(x + r * 0.25, y + r * 0.3, r * 0.55, 0, 7); g.fill() } }
    }
    TapHandler { onTapped: e => { const x = Math.abs(e.position.x - t.width / 2) / t.u, y = e.position.y / t.u; if (x < 372 && y > 240 && y < 884) { mist.requestPaint(); t.wet = 1; dry.restart() } } }
    Timer { id: dry; interval: 5000; onTriggered: t.wet = 0 }
    // the snail, up and down the glass on the right. It needs a quarter of an hour for it
    Canvas {
        id: snail
        property real way: 0.3
        property bool up: true
        width: 64 * t.u; height: 44 * t.u; x: t.width / 2 + 316 * t.u; y: (770 - 230 * way) * t.u; rotation: -90
        transform: Scale { origin.x: snail.width / 2; xScale: snail.up ? 1 : -1 }
        onWidthChanged: requestPaint()
        onPaint: { const g = getContext("2d"); g.reset(); g.scale(t.u, t.u); g.fillStyle = "#b9a27c"; g.beginPath(); g.moveTo(4, 41); g.quadraticCurveTo(20, 32, 44, 33); g.quadraticCurveTo(50, 22, 57, 24); g.quadraticCurveTo(63, 28, 58, 38); g.quadraticCurveTo(56, 42, 48, 42); g.closePath(); g.fill(); g.strokeStyle = "#b9a27c"; g.lineWidth = 1.8; g.lineCap = "round"; g.beginPath(); g.moveTo(55, 25); g.lineTo(54, 15); g.moveTo(59, 26); g.lineTo(62, 17); g.stroke();
                   g.fillStyle = "#8a4f2a"; g.beginPath(); g.arc(28, 22, 16, 0, 7); g.fill(); g.strokeStyle = "#e0b27a"; g.lineWidth = 2.6; g.beginPath(); for (let a = 0; a < 14; a += 0.3) { const r = 14 - a, x = 28 + Math.cos(a) * r, y = 22 + Math.sin(a) * r; if (a) g.lineTo(x, y); else g.moveTo(x, y) } g.stroke() }
        Timer { interval: 500; repeat: true; running: t.win?.seen === true; onTriggered: { snail.way += (snail.up ? 1 : -1) / 1800; if (snail.way >= 1) snail.up = false; if (snail.way <= 0) snail.up = true } }
    }
}
