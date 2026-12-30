import QtQuick
import Quickshell
import ".."
import "pets.js" as Pets

// What the old code opens: a cat on the roofs at night. Space, up or a click jumps, longer is higher
Scope {
    id: g
    property bool open: false
    Connections { target: Extras; function onAct(id, what) { if (id === "secretcode") g.open = true } }
    property int best: 0
    Kept { id: kept; name: "rooftops"; onRead: s => { const n = JSON.parse(s)?.best; if (n > 0 && n < 1e6) g.best = Math.floor(n) } }
    LazyLoader {
        active: g.open
        FloatingWindow {
            id: w
            visible: true; title: "Rooftops"; color: "#101a2b"; implicitWidth: 840; implicitHeight: 360; minimumSize: Qt.size(840, 360); maximumSize: Qt.size(840, 360)
            onClosed: g.open = false
            property string state: "wait"    // wait | run | over
            property real far: 0
            property real y: 0               // of its feet
            property real vy: 0
            property bool ground: true
            property bool holding: false
            property real held: 0
            property var roofs: []           // { x, w, y, kind }
            property var fish: []
            property int ate: 0
            readonly property int score: Math.floor(far / 40) + ate * 10
            readonly property real speed: Math.min(520, 250 + far / 45)
            function more() {
                while (!roofs.length || roofs[roofs.length - 1].x + roofs[roofs.length - 1].w < far + 1200) {
                    const p = roofs[roofs.length - 1], gap = p ? 60 + Math.random() * Math.min(120, 40 + far / 120) : 0, y = p ? Math.max(170, Math.min(285, p.y + Math.random() * 100 - 50)) : 250, wide = p ? 170 + Math.random() * 260 : 900;
                    const r = { x: p ? p.x + p.w + gap : -200, w: wide, y: y, seed: Math.floor(Math.random() * 1000) }; roofs.push(r);
                    if (p && Math.random() < 0.7) for (let i = 0, n = 1 + Math.floor(Math.random() * 3), s = r.x + 40 + Math.random() * (wide - 140); i < n; i++) fish.push({ x: s + i * 30, y: y - 40 - (Math.random() < 0.4 ? 50 : 0) });
                }
                roofs = roofs.filter(r => r.x + r.w > far - 200); fish = fish.filter(f => f.x > far - 200);
            }
            function start() { roofs = []; fish = []; far = 0; ate = 0; vy = 0; more(); y = 250; ground = true; state = "run" }
            function jump() { if (state !== "run") { if (state === "wait" || since.running === false) start(); return } if (ground) { vy = -430; ground = false; held = 0 } holding = true }
            function step(dt) {
                far += speed * dt; if (holding && held < 0.24 && vy < 0) { held += dt; vy -= 1150 * dt } vy += 1350 * dt;
                const x = far + 150, was = y; y += vy * dt; ground = false;
                for (const r of roofs) if (x + 24 > r.x && x - 24 < r.x + r.w && was <= r.y + 6 && y >= r.y && vy >= 0) { y = r.y; vy = 0; ground = true }
                fish = fish.filter(f => { if (Math.abs(f.x - x) < 34 && f.y > y - 56 && f.y < y + 8) { ate++; return false } return true });
                more(); if (y > 430) { state = "over"; since.restart(); if (score > g.best) { g.best = score; kept.keep({ best: score }) } }
            }
            Timer { id: since; interval: 500 }
            Component.onCompleted: { more(); y = 250 }
            FrameAnimation { running: w.state === "run" && w.backingWindowVisible; onTriggered: { const d = Math.min(0.05, frameTime); w.step(d / 2); w.step(d / 2); cv.requestPaint() } }
            Canvas {
                id: cv
                anchors.fill: parent; focus: true
                Keys.onPressed: e => { if (e.key === Qt.Key_Escape) g.open = false; else if ([Qt.Key_Space, Qt.Key_Up, Qt.Key_Return].includes(e.key) && !e.isAutoRepeat) w.jump() }
                Keys.onReleased: e => { if (!e.isAutoRepeat) w.holding = false }
                onPaint: {
                    const c = getContext("2d"), W = width, H = height; c.reset();
                    const s = c.createLinearGradient(0, 0, 0, H); s.addColorStop(0, "#101a2b"); s.addColorStop(1, "#33506b"); c.fillStyle = s; c.fillRect(0, 0, W, H);
                    for (let i = 0; i < 50; i++) { c.fillStyle = i % 3 ? "#5d7690" : "#c9d6de"; c.fillRect(((i * 137.5 - w.far * 0.02) % W + W) % W, (i * 53) % 190, 2, 2) }
                    c.fillStyle = "#f3e9c8"; c.beginPath(); c.arc(660, 74, 30, 0, 7); c.fill(); c.fillStyle = "#e0d3a8"; c.fillRect(646, 62, 10, 8); c.fillRect(668, 82, 12, 8);
                    for (let i = -1; i < 14; i++) { const k = Math.floor(w.far * 0.25 / 74) + i, x = k * 74 - w.far * 0.25, h = 90 + (k * 7919 % 97 + 97) % 97; c.fillStyle = "#1d3146"; c.fillRect(x, H - h, 74, h); c.fillStyle = "#c89a55"; for (let a = 0; a < 6; a++) if ((k * 31 + a * 17) % 5 === 0) c.fillRect(x + 12 + (a % 3) * 20, H - h + 14 + Math.floor(a / 3) * 26, 7, 9) }
                    for (const r of w.roofs) { const x = Math.round(r.x - w.far); if (x > W) continue; c.fillStyle = "#6b3f36"; c.fillRect(x + 8, r.y, r.w - 16, H); c.fillStyle = "#b3563f"; c.fillRect(x, r.y, r.w, 14); c.fillStyle = "#8d4232"; for (let i = 0; i < r.w - 8; i += 16) c.fillRect(x + i, r.y + 10, 8, 4); c.fillStyle = "#d8735a"; c.fillRect(x, r.y, r.w, 3);
                        for (let i = 26, n = 0; i < r.w - 44; i += 46, n++) for (let j = 34; r.y + j < H; j += 46) { c.fillStyle = (r.seed + n * 5 + j) % 3 ? "#472a28" : "#f0c06c"; c.fillRect(x + i, r.y + j, 18, 24) } }
                    for (const f of w.fish) { const x = Math.round(f.x - w.far); c.fillStyle = "#8fd0d8"; c.fillRect(x - 8, f.y - 4, 14, 8); c.fillRect(x - 5, f.y - 6, 8, 12); c.fillRect(x + 6, f.y - 6, 4, 4); c.fillRect(x + 6, f.y + 2, 4, 4); c.fillStyle = "#17324a"; c.fillRect(x - 5, f.y - 2, 2, 2) }
                    const p = Pets.PETS.cat, u = 3, rows = w.state === "wait" ? p.sit : p.walk[w.ground ? Math.floor(w.far / 22) % 4 : 1]; rows.forEach((r, y) => { for (let x = 0; x < r.length; x++) if (p.ink[r[x]]) { c.fillStyle = p.ink[r[x]]; c.fillRect(150 - 33 + x * u, Math.round(w.y) - 45 + y * u, u, u) } });
                }
                MouseArea { anchors.fill: parent; onPressed: w.jump(); onReleased: w.holding = false }
                Label { anchors { right: parent.right; top: parent.top; margins: 16 } text: w.score + (g.best ? "   best " + g.best : ""); color: "#f3e9c8"; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Label { visible: w.state !== "run"; x: 24; y: 20; text: w.state === "wait" ? "You found it. Space jumps, longer is higher" : "Down it went. Space for another go"; color: "#f3e9c8"; font.pixelSize: Theme.px(15); font.weight: Font.DemiBold }
            }
        }
    }
}
