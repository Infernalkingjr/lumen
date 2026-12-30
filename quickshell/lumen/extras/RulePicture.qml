import QtQuick
import ".."

// A picture made by a rule and a bit of luck. It's drawn line by line in the theme's colours, and stands still when it's done.
// The next one comes after a while, or with a double click. No two are the same
Item {
    id: d
    property var win
    readonly property int level: 1
    readonly property string kind: Extras.opt("rules", "kind")
    readonly property real every: Extras.opt("rules", "every") * 60000
    property real since: 0
    property int seed: 0
    property string rule: ""
    readonly property bool ready: width > 10 && height > 10
    function next() { since = Date.now(); seed = 1 + Math.floor(Math.random() * 2147483000); rule = kind === "any" ? ["streams", "rings", "tiles", "ridges"][Math.floor(Math.random() * 4)] : kind; cv.begin() }
    onReadyChanged: if (ready && !seed) next()
    onKindChanged: if (ready) next()
    Connections { target: Theme; function onAccentChanged() { again.restart() } }
    Timer { id: again; interval: 900; onTriggered: if (d.seed) cv.begin() }       // the same picture in the new colours
    onWidthChanged: if (seed) again.restart()
    TapHandler { onDoubleTapped: d.next() }
    Timer { interval: 30000; repeat: true; running: d.win?.seen === true && d.every > 0; onTriggered: if (Date.now() - d.since >= d.every) d.next() }
    Component.onCompleted: { if (ready && !seed) next(); win.whole++ }
    Component.onDestruction: if (win) win.whole--
    Rectangle { anchors.fill: parent; color: Theme.bg }
    Canvas {
        id: cv
        anchors.fill: parent; opacity: 0
        Behavior on opacity { NumberAnimation { duration: Theme.ms(500) } }
        property var work: null      // draws a bit more each time, and says false when it's done
        property bool wipe: false
        function begin() { work = null; opacity = 0; turn.restart() }
        Timer { id: turn; interval: Theme.ms(500) + 20; onTriggered: { cv.work = cv.make(); cv.wipe = true; cv.opacity = 1; cv.requestPaint() } }
        Timer { interval: 33; repeat: true; running: cv.work !== null && d.win?.seen === true; onTriggered: cv.requestPaint() }
        onPaint: { const g = getContext("2d"); if (wipe) { g.reset(); wipe = false } if (work && !work(g)) work = null }
        function make() {
            let sd = d.seed; const rnd = () => (sd = (sd * 48271) % 2147483647) / 2147483647, ran = (a, b) => a + (b - a) * rnd(), pick = l => l[Math.floor(rnd() * l.length)];
            const W = width, H = height, u = H / 1080, all = [Theme.accent, Theme.accent2, Theme.cyan, Theme.green, Theme.yellow, Theme.red, Theme.blue].map(String), one = 1 + Math.floor(rnd() * 6), inks = [all[0], all[one], all[1 + (one + 2) % 6]], line = String(Theme.overlay);
            // smooth noise with its own numbers
            const P = []; for (let i = 0; i < 256; i++) P.push(rnd()); const at = (x, y) => P[(x & 15) + (y & 15) * 16], sm = t => t * t * (3 - 2 * t);
            const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), a = sm(x - i), b = sm(y - j); return (at(i, j) * (1 - a) + at(i + 1, j) * a) * (1 - b) + (at(i, j + 1) * (1 - a) + at(i + 1, j + 1) * a) * b };
            if (d.rule === "streams") {      // threads that follow the same wind and never cross
                const cell = 7 * u, taken = {}, scale = ran(0.7, 1.7) / H, turn = ran(1.2, 3.2), base = ran(0, 6.28), wide = pick([2, 3.4, 5]) * u, step = 3 * u; let tries = 0;
                const free = (x, y) => { const i = Math.floor(x / cell), j = Math.floor(y / cell); for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) if (taken[(i + a) * 10000 + j + b]) return false; return true };
                return g => {
                    g.lineCap = "round"; g.lineJoin = "round";
                    for (let k = 0; k < 26; k++) {
                        if (++tries > 5200) return false;
                        let x = ran(-20, W + 20), y = ran(-20, H + 20); const pts = [];
                        for (let s = 0; s < 260 && x > -40 && y > -40 && x < W + 40 && y < H + 40 && free(x, y); s++) { pts.push([x, y]); const a = base + (noise(x * scale * 3 + 40, y * scale * 3 + 40) - 0.5) * 3.77 * turn; x += Math.cos(a) * step; y += Math.sin(a) * step }
                        if (pts.length < 12) continue;
                        for (const p of pts) taken[Math.floor(p[0] / cell) * 10000 + Math.floor(p[1] / cell)] = true;
                        const n = noise(pts[0][0] * scale * 3.6 + 7, pts[0][1] * scale * 3.6 + 3); g.strokeStyle = n < 0.44 ? inks[0] : n < 0.6 ? inks[1] : rnd() < 0.72 ? line : inks[2]; g.lineWidth = wide * ran(0.7, 1.25);
                        g.beginPath(); g.moveTo(pts[0][0], pts[0][1]); for (let i = 1; i < pts.length; i++) g.lineTo(pts[i][0], pts[i][1]); g.stroke();
                    }
                    return true;
                };
            }
            if (d.rule === "rings") {        // a few balls of thread
                const n = 3 + Math.floor(rnd() * 3), cs = []; for (let i = 0; i < n; i++) cs.push({ x: W * (0.1 + 0.8 * (i + rnd()) / n), y: H * ran(0.22, 0.8), r: ran(120, 330) * u, k: 0, m: Math.floor(ran(60, 110)), rough: ran(0.1, 0.42), f: ran(0.8, 2.4), ink: inks[i % 3], o: rnd() * 90 });
                return g => {
                    let busy = false;
                    for (const c of cs) for (let q = 0; q < 2 && c.k < c.m; q++, c.k++) {
                        busy = true; const f = c.k / c.m, R = c.r * (0.12 + 0.88 * f); g.strokeStyle = Theme.alpha(Qt.color(c.ink), 0.2 + 0.6 * f * f * f); g.lineWidth = (0.9 + 0.7 * f) * u; g.beginPath();
                        for (let i = 0; i <= 120; i++) { const a = i / 120 * 6.28319, r = R * (1 + (noise(Math.cos(a) * c.f + 20 + f * 2.2 + c.o, Math.sin(a) * c.f + 20 + c.o) - 0.5) * c.rough * 2 * (1.2 - f * 0.5)); if (i) g.lineTo(c.x + Math.cos(a) * r, c.y + Math.sin(a) * r); else g.moveTo(c.x + r, c.y) }
                        g.stroke();
                    }
                    return busy;
                };
            }
            if (d.rule === "tiles") {        // quarter circles and squares, like tiles somebody laid by hand
                const s = H / pick([5, 6, 8]), nx = Math.ceil(W / s), ny = Math.ceil(H / s), order = []; for (let i = 0; i < nx * ny; i++) order.push(i); for (let i = order.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)), x = order[i]; order[i] = order[j]; order[j] = x }
                const cols = [...inks, String(Theme.surface2), String(Theme.surface2), line, String(Theme.bg)], off = (W - nx * s) / 2; let k = 0;
                return g => {
                    for (let q = 0; q < 2; q++) {
                        if (k >= order.length) return false;
                        const i = order[k++], a = pick(cols), b = pick(cols.filter(c => c !== a)), kind = Math.floor(rnd() * 7);
                        g.save(); g.translate(off + (i % nx + 0.5) * s, (Math.floor(i / nx) + 0.5) * s); g.rotate(Math.floor(rnd() * 4) * Math.PI / 2); g.translate(-s / 2, -s / 2); g.fillStyle = a; g.fillRect(-0.5, -0.5, s + 1, s + 1); g.fillStyle = b;
                        const pie = (x, y, r, from, to) => { g.beginPath(); g.moveTo(x, y); g.arc(x, y, r, from, to); g.closePath(); g.fill() }, Q = Math.PI / 2;
                        if (kind < 2) { pie(0, 0, s, 0, Q); if (kind) { g.fillStyle = a; pie(0, 0, s / 2, 0, Q) } }
                        else if (kind === 2) pie(s / 2, s / 2, s * 0.34, 0, 6.2832);
                        else if (kind === 3) { pie(0, s / 2, s / 2, -Q, Q); pie(s / 2, s / 2, s / 2, -Q, Q) }
                        else if (kind === 4) { g.beginPath(); g.moveTo(0, 0); g.lineTo(s, 0); g.lineTo(0, s); g.closePath(); g.fill() }
                        else if (kind === 5) for (let l = 0; l < 4; l++) g.fillRect(-0.5, s * (l + 0.25) / 4, s + 1, s / 8);
                        else { pie(0, 0, s / 2, 0, Q); pie(s, s, s / 2, 2 * Q, 3 * Q) }
                        g.restore();
                    }
                    return true;
                };
            }
            // ridges: hills behind hills, each one line
            const n = 46, amp = ran(150, 260) * u, fx = ran(2.2, 4.6) / W, mid = ran(0.3, 0.7) * W, sun = [ran(0.2, 0.8) * W, ran(0.16, 0.3) * H, ran(70, 130) * u]; let k = -1;
            return g => {
                if (k < 0) { g.fillStyle = inks[1]; g.beginPath(); g.arc(sun[0], sun[1], sun[2], 0, 7); g.fill(); k = 0; return true }
                if (k >= n) return false;
                const f = k++ / (n - 1), y0 = H * (0.38 + 0.7 * f); g.beginPath(); g.moveTo(-10, H + 10);
                for (let x = -10; x <= W + 10; x += 6 * u) { const e = 0.25 + 0.95 * Math.exp(-Math.pow((x - mid) / (W * 0.27), 2)), h = noise(x * fx * 1.6 + 3, f * 5.5) * 0.65 + noise(x * fx * 5 + 1, f * 11 + 5) * 0.28 + noise(x * fx * 15 + 1, f * 22) * 0.1; g.lineTo(x, y0 - Math.pow(h, 1.5) * amp * e * 1.7) }
                g.lineTo(W + 10, H + 10); g.closePath(); g.fillStyle = Theme.bg; g.fill(); g.strokeStyle = Theme.mix(Qt.color(inks[0]), Qt.color(inks[2]), f); g.globalAlpha = 0.35 + 0.6 * f; g.lineWidth = (1.1 + 0.9 * f) * u; g.stroke(); g.globalAlpha = 1;
                return true;
            };
        }
    }
}
