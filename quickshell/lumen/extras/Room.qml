import QtQuick
import Quickshell
import QtQuick.Layouts
import ".."
import "room.js" as Kit
import "Light.js" as Light

// A quiet room. The button in the corner opens a box of furniture: click a piece to put it in, drag it where you want it, and drag it off the bottom to take it away.
// Outside it's as light as it is, and it rains when you say so
Item {
    id: r
    property var win
    readonly property int level: 1
    readonly property real u: height / 1080
    readonly property real floor: 850 * u            // where the wall ends
    property var items: Kit.FIRST
    property bool moving: false      // the box is open
    readonly property color paint: Theme.mix(Qt.color({ sand: "#c7b08d", sage: "#94a58c", clay: "#b9806a", ink: "#44525e" }[Extras.opt("room", "wall")]), Theme.accent, 0.05)
    readonly property string cloth: { const c = Theme.mix(Theme.accent, Qt.color("#a89a86"), 0.28); return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    readonly property real hour: clock.date.getHours() + clock.date.getMinutes() / 60
    readonly property var light: Extras.opt("room", "when") === "now" ? Light.at(hour, Prefs.dayAt, Prefs.nightAt) : { night: Extras.opt("room", "when") === "night" ? 1 : 0, dusk: 0 }
    readonly property real night: Math.round(light.night * 10) / 10
    readonly property real dusk: Math.round(light.dusk * (1 - light.night) * 10) / 10
    readonly property bool lit: night > 0.35 || dusk > 0.7
    readonly property bool rain: Extras.opt("room", "rain")
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Component.onCompleted: win.whole++
    Component.onDestruction: if (win) win.whole--
    Kept { id: kept; name: "room"; onRead: s => { const l = Kit.clean(JSON.parse(s)); if (l) r.items = l } }
    function put(l) { items = l; kept.keep(l) }

    // helpers for the drawings: g.r, g.o, g.line, g.poly and g.leaf
    function pen(c) {
        return {
            r: (x, y, w, h, k, q) => { c.fillStyle = k; if (!q) { c.fillRect(x, y, w, h); return } q = Math.min(q, w / 2, h / 2); c.beginPath(); c.moveTo(x + q, y); c.arcTo(x + w, y, x + w, y + h, q); c.arcTo(x + w, y + h, x, y + h, q); c.arcTo(x, y + h, x, y, q); c.arcTo(x, y, x + w, y, q); c.closePath(); c.fill() },
            o: (x, y, w, h, k) => { c.fillStyle = k; c.beginPath(); c.ellipse(x, y, w, h); c.fill() },
            line: (p, k, w) => { c.strokeStyle = k; c.lineWidth = w; c.lineCap = "round"; c.lineJoin = "round"; c.beginPath(); c.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]); c.stroke() },
            poly: (p, k) => { c.fillStyle = k; c.beginPath(); c.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]); c.closePath(); c.fill() },
            leaf: (x, y, a, s, k) => { c.save(); c.translate(x, y); c.rotate(a * Math.PI / 180); c.fillStyle = k; c.beginPath(); c.moveTo(0, 0); c.bezierCurveTo(s * 0.25, -s * 0.42, s * 0.8, -s * 0.3, s, 0); c.bezierCurveTo(s * 0.8, s * 0.3, s * 0.25, s * 0.42, 0, 0); c.fill(); c.strokeStyle = "rgba(230,245,215,0.35)"; c.lineWidth = 2; c.beginPath(); c.moveTo(4, 0); c.lineTo(s * 0.92, 0); c.stroke(); c.restore() }
        };
    }

    // ---------- the empty room, with the window ----------
    readonly property rect glass: Qt.rect(width / 2 - 250 * u, 170 * u, 500 * u, 400 * u)
    Canvas {
        id: room
        anchors.fill: parent
        readonly property string key: [width, height, r.paint, r.night, r.dusk, r.rain].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset(); if (width < 10) return; const u = r.u, W = width / u, F = 850, g = r.pen(c); c.scale(u, u);
            const lin = (a, b, s) => { const l = c.createLinearGradient(0, a, 0, b); s.forEach(([p, k]) => l.addColorStop(p, k)); return l };
            g.r(0, 0, W, F, r.paint); c.fillStyle = lin(0, F, [[0, "rgba(0,0,0,0.16)"], [0.5, "rgba(0,0,0,0)"], [1, "rgba(0,0,0,0.10)"]]); c.fillRect(0, 0, W, F);
            // boards along the wall and on the floor
            g.r(0, F - 34, W, 34, "#e9dfca"); g.r(0, F - 34, W, 3, "#fbf5e6"); g.r(0, F - 5, W, 5, "#b7a98c");
            c.fillStyle = lin(F, 1080, [[0, "#8a5f3f"], [1, "#a8764f"]]); c.fillRect(0, F, W, 230); let y = F, n = 5; const rnd = () => (n = (n * 16807) % 2147483647) / 2147483647;
            for (let i = 0; i < 6; i++) { const h = 20 + i * 9; g.r(0, y, W, 2.5, "rgba(50,28,14,0.35)"); for (let x = -rnd() * 300; x < W; x += 240 + rnd() * 260) { g.r(x, y, 2.5, h, "rgba(50,28,14,0.35)"); g.r(x, y + 2, 240, h - 2, `rgba(${rnd() < 0.5 ? "255,220,170" : "40,20,8"},${0.03 + rnd() * 0.06})`) } y += h }
            // the window: sky, a town far away, and its frame
            const X = W / 2 - 250, Y = 170, w = 500, h = 400, sky = (d, e, q) => String(Theme.mix(Theme.mix(Qt.color(d), Qt.color(e), r.dusk), Qt.color(q), r.night));
            g.r(X - 26, Y - 26, w + 52, h + 52, "#f3ead6", 6); g.r(X - 26, Y + h + 20, w + 52, 8, "#c9bb9d", 3);
            c.fillStyle = lin(Y, Y + h, r.rain ? [[0, sky("#8fa3ad", "#8d8480", "#141d27")], [1, sky("#c3ced1", "#cfae98", "#2b3b49")]] : [[0, sky("#79b5d3", "#5b86a0", "#0c1826")], [1, sky("#dcecea", "#f4b07c", "#27405a")]]); c.fillRect(X, Y, w, h);
            c.save(); c.beginPath(); c.rect(X, Y, w, h); c.clip();
            if (r.night > 0.5 && !r.rain) { for (let i = 0; i < 46; i++) g.o(X + rnd() * w, Y + rnd() * h * 0.6, 2.4, 2.4, `rgba(243,238,220,${0.3 + rnd() * 0.6})`); g.o(X + 372, Y + 44, 54, 54, "#f1ead2"); g.o(X + 386, Y + 58, 12, 12, "#d8d0b4"); g.o(X + 404, Y + 74, 8, 8, "#d8d0b4") } else if (r.night <= 0.5) { for (const [a, b, s] of [[60, 70, 1], [300, 120, 0.8]]) { const k = r.rain ? "rgba(110,122,130,0.6)" : "rgba(255,255,255,0.8)"; g.o(X + a, Y + b, 90 * s, 34 * s, k); g.o(X + a + 28 * s, Y + b - 18 * s, 60 * s, 46 * s, k); g.o(X + a + 62 * s, Y + b - 2 * s, 74 * s, 32 * s, k) } }
            for (let x = 0, i = 0; x < w; i++) { const b = 34 + rnd() * 44, t = 70 + rnd() * 100; g.r(X + x, Y + h - t, b, t, sky(i % 2 ? "#8fa0a6" : "#7d9097", "#85736e", i % 2 ? "#142230" : "#101b27")); for (let a = 8; a < b - 10; a += 13) for (let q = 12; q < t - 12; q += 18) if (r.lit ? rnd() < 0.45 : false) g.r(X + x + a, Y + h - t + q, 6, 9, "#f2c677"); x += b }
            c.restore();
            g.r(X + w / 2 - 7, Y, 14, h, "#f3ead6"); g.r(X, Y + h * 0.44, w, 12, "#f3ead6"); g.r(X, Y, w, 7, "rgba(60,40,20,0.18)");
            // curtains
            for (const side of [0, 1]) { const x0 = side ? X + w - 24 : X - 86; for (let i = 0; i < 5; i++) g.r(x0 + i * 22, Y - 50, 22, h + 128, i % 2 ? "#e9dcc2" : "#dccdb0", 5) } g.r(X - 120, Y - 62, w + 240, 11, "#5b3d2a", 5); g.o(X - 134, Y - 67, 21, 21, "#5b3d2a"); g.o(X + w + 113, Y - 67, 21, 21, "#5b3d2a");
        }
    }
    // rain on the window
    Item {
        x: r.glass.x + 24 * r.u; y: r.glass.y; width: r.glass.width - 48 * r.u; height: r.glass.height; clip: true; visible: r.rain
        property real t: 0
        id: wet
        Timer { interval: 90; repeat: true; running: r.rain && r.win?.seen === true; onTriggered: wet.t += 0.09 }
        Repeater { model: r.rain ? 46 : 0; Rectangle { required property int index; readonly property real way: (index * 0.377 + wet.t * (0.9 + (index % 5) * 0.12)) % 1; x: ((index * 0.6180) % 1) * wet.width - way * 14 * r.u; y: way * (wet.height + 40 * r.u) - 30 * r.u; width: 1.6 * r.u; height: (16 + index % 4 * 5) * r.u; rotation: 5; antialiasing: true; color: "#dfeaf0"; opacity: 0.34 } }
        Rectangle { x: wet.width / 2 - 7 * r.u; width: 14 * r.u; height: wet.height; color: "#f3ead6" }
        Rectangle { y: wet.height * 0.44; width: wet.width; height: 12 * r.u; color: "#f3ead6" }
    }

    // ---------- the furniture ----------
    Item {
        id: stage
        anchors.fill: parent
        Repeater {
            model: ScriptModel { values: r.items }
            Item {
                id: it
                required property var modelData
                required property int index
                readonly property var kit: Kit.KIT[modelData.what]
                readonly property bool hung: kit.on === "wall"
                property real px: modelData.x * r.width
                property real py: hung ? modelData.y * r.height : r.floor + (kit.flat ? 62 : modelData.what === "cat" || modelData.what === "table" ? 74 : 26) * r.u - height
                readonly property bool out: grab.active && py + height / 2 > r.height - 90 * r.u && grab.low
                width: kit.w * r.u; height: kit.h * r.u; x: px; y: py; opacity: out ? 0.35 : 1
                z: kit.flat ? 0 : hung ? 1 : modelData.what === "cat" ? 6 : modelData.what === "table" || modelData.what === "chair" ? 4 : 2
                Canvas {
                    anchors.fill: parent
                    readonly property string key: [width, height, r.cloth, r.lit].join()
                    onKeyChanged: requestPaint()
                    onPaint: { const c = getContext("2d"); c.reset(); c.scale(r.u, r.u); it.kit.draw(r.pen(c), r.cloth, r.lit) }
                }
                Repeater {       // the hands of a clock are right
                    model: it.kit.clock ? 2 : 0
                    Rectangle { required property int index; x: it.width / 2 - width / 2; y: it.height / 2 - height; width: (index ? 3.4 : 5) * r.u; height: (index ? 33 : 22) * r.u; radius: width / 2; color: "#2b2f36"; antialiasing: true; transformOrigin: Item.Bottom; rotation: index ? clock.date.getMinutes() * 6 : r.hour * 30 }
                }
                Rectangle { anchors { fill: parent; margins: -4 } visible: r.moving && (hov.hovered || grab.active); color: "transparent"; border.width: 2; border.color: Theme.accent; radius: 8 }
                HoverHandler { id: hov; enabled: r.moving; cursorShape: Qt.OpenHandCursor }
                DragHandler {
                    id: grab
                    enabled: r.moving; target: null
                    property point from
                    property bool low: false
                    onActiveChanged: {
                        if (active) { from = Qt.point(it.px, it.py); low = false; return }
                        const l = r.items.slice(), i = l.indexOf(it.modelData); if (i < 0) return;
                        if (it.out || low) l.splice(i, 1); else l[i] = { what: it.modelData.what, x: it.px / r.width, y: it.hung ? it.py / r.height : 0 };
                        r.put(l);
                    }
                    onTranslationChanged: { if (!active) return; it.px = from.x + translation.x; low = from.y + translation.y + it.height > r.height - (it.hung ? 200 : -10) * r.u; if (it.hung) it.py = Math.max(0, from.y + translation.y); else it.py = from.y + Math.max(0, translation.y > 60 * r.u ? translation.y : 0) }
                }
            }
        }
    }
    // the dark of the evening, with the lamps in it
    Rectangle { anchors.fill: parent; color: "#0c1420"; opacity: r.night * 0.46; z: 1 }
    Rectangle { anchors.fill: parent; color: "#d9692e"; opacity: r.dusk * 0.10; z: 1 }
    Repeater {
        model: r.lit ? r.items.filter(i => Kit.KIT[i.what].light) : []
        Canvas {
            id: glow
            required property var modelData
            readonly property var kit: Kit.KIT[modelData.what]
            readonly property real big: kit.light[2] * 2 * r.u
            z: 2; width: big; height: big; opacity: Math.max(r.night, r.dusk * 0.6)
            x: modelData.x * r.width + kit.light[0] * r.u - big / 2; y: (kit.on === "wall" ? modelData.y * r.height : r.floor + (26 - kit.h) * r.u) + kit.light[1] * r.u - big / 2
            onWidthChanged: requestPaint()
            onPaint: { const c = getContext("2d"); c.reset(); const m = width / 2, cool = modelData.what === "desk", l = c.createRadialGradient(m, m, 0, m, m, m), k = cool ? "170,215,225" : "255,196,110"; for (const [p, a] of [[0, 0.52], [0.18, 0.34], [0.45, 0.13], [0.75, 0.03], [1, 0]]) l.addColorStop(p, `rgba(${k},${cool ? a * 0.5 : a})`); c.fillStyle = l; c.fillRect(0, 0, width, height) }
        }
    }

    // ---------- the box of furniture ----------
    Rectangle {
        z: 9; anchors { left: parent.left; bottom: parent.bottom; margins: 22 } width: 44; height: 44; radius: Theme.r(22); color: Theme.alpha(Theme.bg, corner.hovered || r.moving ? 0.92 : 0.5)
        opacity: corner.hovered || r.moving ? 1 : 0.6
        Icon { anchors.centerIn: parent; name: r.moving ? "check" : "chair"; size: 22; color: r.moving ? Theme.accent : Theme.text }
        HoverHandler { id: corner; cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: r.moving = !r.moving }
    }
    Rectangle {
        visible: r.moving; z: 9; anchors { left: parent.left; leftMargin: 78; right: parent.right; rightMargin: 22; bottom: parent.bottom; bottomMargin: 22 } height: 116; radius: Theme.r(22); color: Theme.alpha(Theme.bg, 0.94)
        MouseArea { anchors.fill: parent }
        ListView {
            anchors { fill: parent; margins: 10 } orientation: ListView.Horizontal; spacing: 8; clip: true; model: Object.keys(Kit.KIT); boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: card
                required property string modelData
                readonly property var kit: Kit.KIT[modelData]
                width: 92; height: 96; radius: Theme.r(14); color: ch.hovered ? Theme.surface2 : Theme.surface
                Canvas { id: small; readonly property real s: Math.min(74 / card.kit.w, 58 / card.kit.h); width: card.kit.w * s; height: card.kit.h * s; x: (92 - width) / 2; y: 8 + (58 - height) / 2; onPaint: { const c = getContext("2d"); c.reset(); c.scale(s, s); card.kit.draw(r.pen(c), r.cloth, true) } }
                Label { anchors { bottom: parent.bottom; bottomMargin: 7; left: parent.left; right: parent.right } horizontalAlignment: Text.AlignHCenter; text: card.kit.name; font.pixelSize: 11; color: Theme.subtext }
                HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: if (r.items.length < 40) r.put([...r.items, { what: card.modelData, x: 0.46 + Math.random() * 0.06 - card.kit.w * r.u / r.width / 2, y: 0.1 }]) }
            }
        }
    }
}
