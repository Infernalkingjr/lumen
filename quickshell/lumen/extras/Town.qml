import QtQuick
import Quickshell
import ".."
import "town.js" as Kit
import "Light.js" as Light

// A small town in pixels. Every task you finish builds one more thing in it. It counts from the day this was switched on
Item {
    id: t
    property var win
    readonly property int level: 1
    readonly property int px: Math.max(2, Math.round(height / 270))
    readonly property int w: Math.ceil(width / px)
    readonly property int h: Math.ceil(height / px)
    property int built: 0
    property int fresh: -1           // the one that was built just now
    property bool known: false
    readonly property var plan: Kit.plan(built, w)
    // the light: day, evening and night
    readonly property real hour: clock.date.getHours() + clock.date.getMinutes() / 60
    readonly property var light: Light.at(hour, Prefs.dayAt, Prefs.nightAt)
    readonly property real night: Math.round(light.night * 8) / 8
    readonly property real dusk: Math.round(light.dusk * (1 - light.night * 0.6) * 8) / 8
    readonly property bool lamps: night > 0.3 || dusk > 0.6
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Component.onCompleted: win.whole++
    Component.onDestruction: if (win) win.whole--

    // ---------- the tasks. Only on the first screen, so two screens don't count one twice ----------
    readonly property bool counts: win.modelData === Quickshell.screens[0]
    property int did: 0
    Kept { id: kept; name: "town"; onRead: s => { const n = JSON.parse(s)?.built; if (Number.isInteger(n) && n >= 0 && n < 100000) t.built = n } }
    Timer { id: settle; interval: 2500; running: true; onTriggered: { t.did = Todo.done; t.known = true } }       // the list is read first
    Connections {
        target: Todo
        function onDoneChanged() { if (!t.known) return; const n = Todo.done - t.did; t.did = Todo.done; if (n > 0 && n < 6) { t.fresh = t.built; t.built += n; if (t.counts) kept.keep({ built: t.built }); pop.restart() } }
    }
    NumberAnimation { id: pop; target: t; property: "rise"; from: 0; to: 1; duration: Theme.ms(900); easing.type: Easing.OutCubic }
    property real rise: 1

    function tint(c) {       // a colour by this light
        const q = Qt.color(c); let r = q.r, g = q.g, b = q.b;
        r = r * (1 + dusk * 0.10); g = g * (1 - dusk * 0.10); b = b * (1 - dusk * 0.22);
        const n = night * 0.78; return Qt.rgba(Math.min(1, r * (1 - n) + 0.035 * n), Math.min(1, g * (1 - n) + 0.065 * n), Math.min(1, b * (1 - n * 0.86) + 0.12 * n), 1);
    }
    readonly property var ground: [Math.round(h * 0.60), Math.round(h * 0.755), Math.round(h * 0.93)]       // the three streets, from the top. The front one fills first
    function street(s) { return ground[[1, 2, 0][s]] }

    Canvas {
        id: land
        anchors.fill: parent; smooth: false
        readonly property string key: [t.w, t.h, t.px, t.night, t.dusk].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset(); if (t.w < 10) return; g.scale(t.px, t.px);
            const c = {}, ink = k => c[k] || (c[k] = String(t.tint(k))), p = (x, y, w, h, k) => { g.fillStyle = k; g.fillRect(x, y, w, h) };
            let sd = 9; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647;
            // the sky, in bands
            const top = Theme.mix(Theme.mix(Qt.color("#6fb1d6"), Qt.color("#4f7f9e"), t.dusk), Qt.color("#0b1626"), t.night), low = Theme.mix(Theme.mix(Qt.color("#d3e8ea"), Qt.color("#f3a469"), t.dusk), Qt.color("#1f3549"), t.night), line = Math.round(t.h * 0.52);
            for (let i = 0; i < 14; i++) p(0, Math.floor(line * i / 14), t.w, Math.ceil(line / 14) + 1, String(Theme.mix(top, low, Math.pow(i / 13, 1.3))));
            p(0, line, t.w, 16, String(low));
            if (t.night > 0.4) for (let i = 0; i < 120; i++) p(Math.floor(rnd() * t.w), Math.floor(rnd() * line * 0.85), 1, 1, Theme.alpha(Qt.color("#f3efdc"), (0.3 + 0.6 * rnd()) * t.night));
            const sx = Math.round(t.w * 0.78), sy = Math.round(t.h * (t.dusk > 0.4 && t.night < 0.4 ? 0.40 : 0.17)); if (t.night > 0.5) { p(sx - 4, sy - 6, 8, 12, "#efe8cf"); p(sx - 6, sy - 4, 12, 8, "#efe8cf"); p(sx + 1, sy - 3, 2, 2, "#d3ccb2"); p(sx - 3, sy + 1, 3, 2, "#d3ccb2") } else { const s = t.dusk > 0.4 ? "#ffd9a0" : "#fff3c9"; p(sx - 5, sy - 8, 10, 16, s); p(sx - 8, sy - 5, 16, 10, s); p(sx - 7, sy - 7, 14, 14, s) }
            // far hills and woods
            const hills = (base, amp, len, col, o) => { for (let x = 0; x < t.w; x++) { const y = Math.round(base - amp * (0.5 + 0.5 * Math.sin(x / len + o)) - amp * 0.4 * Math.sin(x / len * 2.3 + o * 3)); p(x, y, 1, t.h - y, col) } };
            hills(line + 2, 20, 47, ink("#9db7b4"), 1); hills(line + 9, 14, 31, ink("#7da08e"), 4);
            for (let x = 0; x < t.w; x += 3) { const k = 4 + Math.floor(rnd() * 7), y = line + 9 - Math.round(4 * Math.sin(x / 31)); p(x, y - k, 3, k + 12, ink(rnd() < 0.5 ? "#5e8a6c" : "#547d62")); p(x + 1, y - k - 1, 1, 1, ink("#5e8a6c")) }
            // meadows, each street with its road
            const G = ["#86ab62", "#7da25a", "#739852"], from = [line + 14, t.ground[0] + 9, t.ground[1] + 9];
            for (let s = 0; s < 3; s++) { p(0, from[s], t.w, t.h - from[s], ink(G[s])); for (let i = 0; i < t.w * 0.7; i++) { const x = Math.floor(rnd() * t.w), y = from[s] + Math.floor(rnd() * (t.ground[s] - from[s])), q = rnd(); p(x, y, q < 0.5 ? 2 : 1, 1, ink(q < 0.5 ? Kit.shade(G[s], 0.9) : q < 0.93 ? Kit.shade(G[s], 1.1) : q < 0.97 ? "#f3ecdc" : "#e0b64c")) }
                p(0, t.ground[s] + 2, t.w, 7, ink("#c8b188")); p(0, t.ground[s] + 2, t.w, 1, ink("#dcc8a0")); p(0, t.ground[s] + 8, t.w, 1, ink("#a8926c")); for (let i = 0; i < t.w / 5; i++) p(Math.floor(rnd() * t.w), t.ground[s] + 4 + Math.floor(rnd() * 4), 2, 1, ink("#b49d76")) }
            p(0, t.ground[2] + 9, t.w, t.h, ink("#6a8d4b")); for (let i = 0; i < t.w; i++) { const x = Math.floor(rnd() * t.w), y = t.ground[2] + 10 + Math.floor(rnd() * 12); p(x, y, 1, 2, ink(rnd() < 0.5 ? "#5c7d40" : "#7ba058")) }
            // the sign at the start of the town
            const x = 12, y = t.h - 1; p(x + 9, y - 9, 2, 10, ink("#6b4a32")); p(x, y - 17, 21, 9, ink("#8a6040")); p(x, y - 17, 21, 1, ink("#a5764f"));
        }
    }
    // how many live here, on the sign
    Text { x: 13 * t.px; y: (t.h - 17) * t.px; width: 19 * t.px; horizontalAlignment: Text.AlignHCenter; text: t.built; color: "#f3ecdc"; font.family: Fonts.use("Pixelify Sans"); font.pixelSize: 7 * t.px; opacity: 1 - t.night * 0.4 }
    Canvas {
        id: town
        anchors.fill: parent; smooth: false
        readonly property string key: [t.w, t.h, t.px, t.night, t.dusk, t.built, Math.round(t.rise * 12)].join()
        onKeyChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset(); if (t.w < 10) return; g.scale(t.px, t.px); const c = {}, ink = k => c[k] || (c[k] = String(t.tint(k))), mid = Math.round(t.w / 2);
            for (const s of [2, 0, 1]) for (const b of t.plan.filter(b => b.street === s)) {
                const X = mid + b.x + 1, Y = t.street(s) + 3, up = b.n >= t.fresh && t.fresh >= 0 ? t.rise : 1;
                g.save(); if (up < 1) { g.beginPath(); g.rect(X - 6, Y - 70 * up, 70, 70 * up); g.clip() }
                g.fillStyle = "rgba(20,30,20,0.18)"; if (b.what !== "pond") g.fillRect(X + 1, Y, Kit.WIDTH[b.what], 1);
                const p = (x, y, w, h, k) => { g.fillStyle = ink(k); g.fillRect(X + x, Y - y - h, w, h) };
                const l = (x, y, w, h) => { const on = t.lamps && (b.what === "lamp" || (b.n * 31 + x * 7 + y * 13) % 10 < 7); g.fillStyle = on ? "#ffd27a" : ink("#6f93a3"); g.fillRect(X + x, Y - y - h, w, h); if (on) { g.fillStyle = "rgba(255,200,110,0.16)"; g.fillRect(X + x - 2, Y - y - h - 2, w + 4, h + 4) } else { g.fillStyle = ink("#a9c4cc"); g.fillRect(X + x, Y - y - h, Math.max(1, w - 2), 1) } };
                Kit.DRAW[b.what](p, l, b.n); g.restore();
            }
        }
    }
    // what moves: sails, and smoke. Four times a second, and only while somebody looks
    property int tick: 0
    Timer { interval: 250; repeat: true; running: t.win?.seen === true && t.built > 0; onTriggered: t.tick++ }
    Repeater {
        model: t.plan.filter(b => b.what === "mill")
        Item {
            id: sails
            required property var modelData
            x: (Math.round(t.w / 2) + modelData.x + 17) * t.px; y: (t.street(modelData.street) + 3 - 27) * t.px
            Repeater { model: 4; Rectangle { required property int index; antialiasing: true; x: -t.px; width: 2 * t.px; height: 19 * t.px; color: t.tint("#7a5a3c"); transformOrigin: Item.Top; rotation: index * 90 + t.tick * 3; Rectangle { antialiasing: true; x: 2 * t.px; y: 5 * t.px; width: 4 * t.px; height: 13 * t.px; color: t.tint("#f3ecdc") } } }
        }
    }
    Repeater {
        model: t.plan.filter(b => (b.what === "house" || b.what === "bakery") && b.n % 2 === 0).slice(0, 8)
        Item {
            id: fire
            required property var modelData
            x: (Math.round(t.w / 2) + modelData.x + (modelData.what === "house" ? 19 : 7)) * t.px; y: (t.street(modelData.street) + 3 - (modelData.what === "house" ? 31 : 33)) * t.px
            Repeater { model: 4; Rectangle { required property int index; readonly property int at: (t.tick + index * 4 + fire.modelData.n) % 16; x: Math.round(at * at / 24) * t.px; y: -at * t.px; width: (1 + Math.floor(at / 5)) * t.px; height: width; color: t.tint("#f3ecdc"); opacity: 0.55 * (1 - at / 16) } }
        }
    }
    Rectangle {
        visible: t.known && t.built === 0; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.3 } width: say.implicitWidth + 36; height: 40; radius: Theme.r(20); color: Theme.alpha(Theme.bg, 0.86)
        Label { id: say; anchors.centerIn: parent; text: "Nobody lives here yet. Finish something on your to-do list" }
    }
}
