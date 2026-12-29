import QtQuick
import Quickshell
import ".."
import "sky.js" as Sky
import "stars.js" as Stars

// The sky above a place, as it is now (also by day: the sun is just left out). Drawn again every two minutes, and still in between.
Item {
    id: n
    property var win
    readonly property int level: 1
    readonly property string typed: Extras.opt("nightsky", "place")
    readonly property var place: Places.get(typed)
    readonly property var at: place ?? last ?? { name: "", lat: 45, lon: 0 }
    property var last: null
    onPlaceChanged: if (place) last = place
    readonly property real facing: ({ n: 0, e: 90, s: 180, w: 270 })[Extras.opt("nightsky", "to")]
    readonly property bool lines: Extras.opt("nightsky", "lines")
    readonly property bool names: Extras.opt("nightsky", "names")
    onTypedChanged: typing.restart()
    Timer { id: typing; interval: 1800; onTriggered: Places.look(n.typed) }
    readonly property string wants: [at.lat, at.lon, facing, lines, names, width, height, Math.floor(clock.date.getTime() / 120000)].join()
    onWantsChanged: Qt.callLater(paint)
    property bool late: false
    function paint() { if (width < 10) return; if (win?.seen === false && drawn) { late = true; return } late = false; drawn = true; milk.requestPaint(); sky.requestPaint() }
    property bool drawn: false
    Connections { target: n.win; function onSeenChanged() { if (n.win.seen && n.late) n.paint() } }
    Component.onCompleted: { win.whole++; Places.look(typed) }
    Component.onDestruction: if (win) win.whole--

    readonly property real f: width / 2 / (2 * Math.tan(29 * Math.PI / 180))
    readonly property real ground: height * 0.875
    readonly property real up: 2 * Math.atan((ground - height / 2) / (2 * f)) / Math.PI * 180     // how high the middle of the screen looks
    // [x, y] on the screen, or null when it's behind you
    function put(p) {
        const S = Sky, da = p.az - facing, c = S.sin(up) * S.sin(p.alt) + S.cos(up) * S.cos(p.alt) * S.cos(da); if (c < -0.2) return null;
        const k = 2 / (1 + c); return [width / 2 + f * k * S.cos(p.alt) * S.sin(da), height / 2 - f * k * (S.cos(up) * S.sin(p.alt) - S.sin(up) * S.cos(p.alt) * S.cos(da))];
    }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#050814" } GradientStop { position: 0.55; color: "#0b1326" } GradientStop { position: 0.86; color: "#1d2a40" } GradientStop { position: 0.9; color: "#25324a" } } }
    // the Milky Way, small and soft
    Canvas {
        id: milk
        width: Math.ceil(n.width / 8); height: Math.ceil(n.height / 8); transformOrigin: Item.TopLeft; scale: 8; smooth: true
        onPaint: {
            const c = getContext("2d"); c.reset(); c.globalCompositeOperation = "lighter";
            const lst = Sky.sidereal(clock.date.getTime(), n.at.lon); let seed = 5; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
            for (let l = 0; l < 360; l += 1.5) for (let k = 0; k < 8; k++) {
                const b = (rnd() + rnd() - 1) * 13, g = Sky.fromGalaxy(l, b), o = rnd(), z = rnd(), aa = Sky.toAltAz(g.ra, g.dec, lst, n.at.lat); if (aa.alt < -8) continue;
                const p = n.put(aa); if (!p || p[0] < -150 || p[0] > n.width + 150 || p[1] < -150) continue;
                const core = 0.55 + 0.75 * Math.exp(-Math.pow(Math.min(l, 360 - l) / 55, 2)), rift = Math.abs(b) < 2.2 && l < 80 ? 0.25 : 1, r = (50 + 90 * z) / 8, a = 0.019 * core * rift * (0.35 + 0.9 * o);
                const gr = c.createRadialGradient(p[0] / 8, p[1] / 8, 0, p[0] / 8, p[1] / 8, r); gr.addColorStop(0, Qt.rgba(0.70, 0.74, 0.92, a)); gr.addColorStop(1, Qt.rgba(0.7, 0.74, 0.92, 0)); c.fillStyle = gr; c.fillRect(p[0] / 8 - r, p[1] / 8 - r, 2 * r, 2 * r);
            }
        }
    }
    Canvas {
        id: sky
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d"), S = Stars.STARS, ms = clock.date.getTime(), lst = Sky.sidereal(ms, n.at.lon), big = n.height / 1080; c.reset();
            const where = i => { const aa = Sky.toAltAz(S[i * 4] / 100, S[i * 4 + 1] / 100, lst, n.at.lat); return { alt: aa.alt, p: n.put(aa) } }, font = (px, w) => c.font = (w ?? 500) + " " + Math.round(px * big) + "px '" + Theme.font + "'";
            if (n.lines) {
                c.strokeStyle = "rgba(150,180,235,0.26)"; c.lineWidth = 1.2 * big; c.textAlign = "center";
                for (const [name, paths] of Stars.FIGURES) {
                    let sx = 0, sy = 0, k = 0, low = 0;
                    for (const path of paths) { const pts = path.map(where); for (const q of pts) { if (q.p) { sx += q.p[0]; sy += q.p[1]; k++ } if (q.alt < 1) low++ }
                        for (let i = 1; i < pts.length; i++) { const a = pts[i - 1], b = pts[i]; if (!a.p || !b.p || (a.alt < 0 && b.alt < 0)) continue; const d = Math.hypot(b.p[0] - a.p[0], b.p[1] - a.p[1]), g = 9 * big / d; if (d < 20 * big || d > n.width * 0.5) continue; c.beginPath(); c.moveTo(a.p[0] + (b.p[0] - a.p[0]) * g, a.p[1] + (b.p[1] - a.p[1]) * g); c.lineTo(b.p[0] - (b.p[0] - a.p[0]) * g, b.p[1] - (b.p[1] - a.p[1]) * g); c.stroke() } }
                    if (n.names && k && low < k / 3 && sx / k > 60 && sx / k < n.width - 60 && sy / k > 60) { font(12); c.fillStyle = "rgba(165,190,235,0.55)"; c.fillText(name, sx / k, sy / k + 26 * big) }
                }
            }
            for (let i = S.length / 4 - 1; i >= 0; i--) {
                const q = where(i); if (q.alt < -1 || !q.p || q.p[0] < 0 || q.p[0] > n.width || q.p[1] < 0) continue;
                const m = S[i * 4 + 2] / 10, r = Math.max(0.75, 3.6 - 0.6 * m) * big, dim = Math.min(1, 0.35 + q.alt / 14), col = Sky.colour(S[i * 4 + 3]);
                if (m < 1.8) { const g = c.createRadialGradient(q.p[0], q.p[1], 0, q.p[0], q.p[1], r * 5); g.addColorStop(0, Theme.alpha(Qt.color(col), 0.34 * dim)); g.addColorStop(1, Theme.alpha(Qt.color(col), 0)); c.globalAlpha = 1; c.fillStyle = g; c.fillRect(q.p[0] - r * 5, q.p[1] - r * 5, r * 10, r * 10) }
                c.globalAlpha = dim * Math.min(1, 1.2 - m * 0.11); c.fillStyle = col; c.beginPath(); c.arc(q.p[0], q.p[1], r, 0, 6.2832); c.fill();
            }
            c.globalAlpha = 1; const d = Sky.days(ms); c.textAlign = "left";
            for (const pl of Sky.planets(d)) { const aa = Sky.toAltAz(pl.ra, pl.dec, lst, n.at.lat), p = n.put(aa); if (aa.alt < 0 || !p) continue; const r = Math.max(2, 3.1 - 0.42 * pl.mag) * big; const g = c.createRadialGradient(p[0], p[1], 0, p[0], p[1], r * 5); g.addColorStop(0, Theme.alpha(Qt.color(pl.colour), 0.4)); g.addColorStop(1, Theme.alpha(Qt.color(pl.colour), 0)); c.fillStyle = g; c.fillRect(p[0] - r * 5, p[1] - r * 5, r * 10, r * 10); c.fillStyle = pl.colour; c.beginPath(); c.arc(p[0], p[1], r, 0, 6.2832); c.fill(); if (n.names) { font(12, 600); c.fillText(pl.name, p[0] + r + 6 * big, p[1] + 4 * big) } }
            const mo = Sky.moon(d), ma = Sky.toAltAz(mo.ra, mo.dec, lst, n.at.lat), mp = n.put(ma);
            if (ma.alt > -1 && mp) {
                const r = 17 * big, g = c.createRadialGradient(mp[0], mp[1], r * 0.8, mp[0], mp[1], r * 6); g.addColorStop(0, "rgba(220,228,255," + 0.28 * mo.lit + ")"); g.addColorStop(1, "rgba(220,228,255,0)"); c.fillStyle = g; c.fillRect(mp[0] - r * 6, mp[1] - r * 6, r * 12, r * 12);
                c.fillStyle = "#1a2236"; c.beginPath(); c.arc(mp[0], mp[1], r, 0, 6.2832); c.fill();
                // the lit side points at the sun: along the sky, from the moon to it
                const su = Sky.sun(d), sp = Sky.toAltAz(su.ra, su.dec, lst, n.at.lat), turn = Math.atan2(Sky.sin(sp.alt) * Sky.cos(ma.alt) - Sky.cos(sp.alt) * Sky.sin(ma.alt) * Sky.cos(sp.az - ma.az), Sky.cos(sp.alt) * Sky.sin(sp.az - ma.az));
                c.save(); c.translate(mp[0], mp[1]); c.rotate(-turn); c.fillStyle = "#f1efe4"; c.beginPath(); c.arc(0, 0, r, -Math.PI / 2, Math.PI / 2); const k = r * (1 - 2 * mo.lit); for (let a = 90; a >= -90; a -= 6) c.lineTo(k * Sky.cos(a), r * Sky.sin(a)); c.closePath(); c.fill();
                c.clip(); c.fillStyle = "rgba(120,125,140,0.30)"; for (const [x, y, s] of [[0.1, -0.35, 0.28], [0.42, -0.1, 0.22], [-0.3, -0.2, 0.3], [-0.1, 0.25, 0.2], [0.3, 0.45, 0.16], [-0.45, 0.3, 0.17]]) { c.beginPath(); c.arc(x * r, y * r, s * r, 0, 6.2832); c.fill() } c.restore();
            }
            // hills, and trees on them
            let seed = 11 + n.facing; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647, wave = (x, a) => 16 * Math.sin(x * 0.0031 / big + a) + 9 * Math.sin(x * 0.0083 / big + a * 2.3) + 4 * Math.sin(x * 0.021 / big + a);
            for (const [y0, col, a, trees] of [[-6, "#141d2c", 1 + n.facing, 0], [24, "#0a101a", 3 + n.facing, 1], [74, "#05080e", 5.5 + n.facing, 0]]) {
                c.fillStyle = col; c.beginPath(); c.moveTo(0, n.height); for (let x = 0; x <= n.width; x += 8) c.lineTo(x, n.ground + (y0 + wave(x, a)) * big); c.lineTo(n.width, n.height); c.closePath(); c.fill();
                if (trees) for (let x = rnd() * 30; x < n.width; x += (6 + rnd() * rnd() * 90) * big) { const h = (12 + 26 * rnd()) * big, y = n.ground + (y0 + wave(x, a) + 3) * big, w = h * 0.24; c.beginPath(); c.moveTo(x, y - h); for (let k = 1; k <= 4; k++) { c.lineTo(x + w * k / 4, y - h + h * k / 4); c.lineTo(x + w * k / 4 * 0.6, y - h + h * k / 4) } for (let k = 4; k >= 1; k--) { c.lineTo(x - w * k / 4 * 0.6, y - h + h * k / 4); c.lineTo(x - w * k / 4, y - h + h * k / 4) } c.closePath(); c.fill() }
            }
            font(13, 600); c.textAlign = "center"; for (const [az, t] of [[0, "N"], [45, "NE"], [90, "E"], [135, "SE"], [180, "S"], [225, "SW"], [270, "W"], [315, "NW"]]) { const p = n.put({ alt: 0, az: az }); if (p && p[0] > 20 && p[0] < n.width - 20) { c.fillStyle = "rgba(190,205,235,0.5)"; c.fillText(t, p[0], n.height - 34 * big) } }
        }
    }
    Label { visible: n.names; anchors { right: parent.right; bottom: parent.bottom; margins: 22 } text: n.place === null ? "Can't find " + n.typed : n.place ? n.place.name : ""; color: "#a9b8d6"; opacity: 0.7; font.pixelSize: 12 }
    // now and then a shooting star
    Rectangle {
        id: shoot
        width: 150; height: 1.6; radius: 1; opacity: 0; rotation: 24; transformOrigin: Item.Right
        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#f4f7ff" } }
        ParallelAnimation { id: fly; NumberAnimation { target: shoot; property: "x"; from: shoot.x; to: shoot.x + 420; duration: 700 } NumberAnimation { target: shoot; property: "y"; from: shoot.y; to: shoot.y + 187; duration: 700 } SequentialAnimation { NumberAnimation { target: shoot; property: "opacity"; from: 0; to: 0.9; duration: 160 } NumberAnimation { target: shoot; property: "opacity"; to: 0; duration: 540 } } }
    }
    Timer { interval: 47000; repeat: true; running: n.win?.seen === true && Prefs.animations; onTriggered: { shoot.x = Math.random() * n.width * 0.7; shoot.y = Math.random() * n.height * 0.35; fly.start() } }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
