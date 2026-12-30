import QtQuick
import "ActionRules.js" as Actions

// Extras: what the mouse can do with the island itself. Pull it down like a blind, throw it away, shake it, hold it, or just press it and it gives.
Item {
    id: g
    property var win
    readonly property bool blind: Extras.on("blind") && !win.upright && !win.wideBar
    readonly property bool fling: Extras.on("fling")
    readonly property bool shake: Extras.on("shakeoff")
    readonly property bool drags: blind || fling || shake
    property bool busy: false        // it's on the pointer
    property bool pressed: false
    property real since: 0           // a timer comes late when the computer is busy, so letting go looks at the time too
    readonly property bool wants: drags && (pressed || busy)      // the mouse is told to us wherever it goes then: it stops at the island otherwise
    property bool gone: false        // thrown away
    property bool took: false        // the press was a hold: what comes after it isn't a click
    property real dx: 0
    property real dy: 0
    property real pull: 0
    property real wide: 1
    property real tall: 1
    readonly property bool far: pull > 90
    readonly property string open: Extras.opt("blind", "what")
    readonly property var what: Actions.LIST.find(a => a.id === Actions.part(open).id) ?? Actions.LIST[0]

    property var past: []            // where it was in the last moment: [time, x, y]
    property var turns: []
    property real edge: 0            // the furthest it was before it turned round
    property int way: 0
    property bool over: false        // done with this drag
    function start() { back.stop(); land.stop(); busy = true; over = false; hold.stop(); past = []; turns = []; way = 0; edge = 0 }
    function move(t) {
        if (over || !busy) return;
        const now = Date.now(); past = [...past.filter(p => now - p[0] < 120), [now, t.x, t.y]];
        if (shake) {
            const d = t.x > edge ? 1 : -1;
            if (way === 0) { if (Math.abs(t.x) > 14) { way = d; edge = t.x } }
            else if (d === way) edge = t.x;
            else if (Math.abs(t.x - edge) > 22) { way = d; edge = t.x; turns = [...turns.filter(n => now - n < 1100), now]; if (turns.length >= 4) { over = true; settle(); Notifs.clearAll(); if (win.panel) Lumen.close(); Action.show("delete_sweep", "All clear"); return } }
        }
        const down = win.bottom ? -t.y : t.y;
        if (blind && (win.mode === "compact" || win.mode === "hover") && turns.length === 0) { pull = down <= 0 ? 0 : down < 160 ? down : 160 + (down - 160) * 0.3; dx = t.x * 0.08; return }
        pull = 0; dx = t.x * 0.4; dy = win.attached && !win.upright && down < 0 ? 0 : t.y * 0.4;
    }
    function end() {
        busy = false; if (over) return;
        const a = past[0], b = past[past.length - 1], ms = b && a ? b[0] - a[0] : 0, late = b ? Date.now() - b[0] : 999, vx = ms > 8 ? (b[1] - a[1]) / ms : 0, vy = ms > 8 ? (b[2] - a[2]) / ms : 0, v = Math.hypot(vx, vy);
        if (fling && late < 150 && v > 1.1) { pull = 0; gone = true; away.ux = vx / v; away.uy = vy / v; away.restart(); return }
        if (blind && far) { pull = 0; settle(); Action.act(open); return }
        settle();
    }
    function settle() { pull = 0; back.restart() }
    ParallelAnimation { id: back; NumberAnimation { target: g; property: "dx"; to: 0; duration: Theme.ms(520); easing.type: Easing.OutElastic; easing.amplitude: 1; easing.period: 0.42 } NumberAnimation { target: g; property: "dy"; to: 0; duration: Theme.ms(520); easing.type: Easing.OutElastic; easing.amplitude: 1; easing.period: 0.42 } }
    // out of the screen, a moment of nothing, and it drops in again
    SequentialAnimation {
        id: away
        property real ux: 0
        property real uy: 0
        ParallelAnimation { NumberAnimation { target: g; property: "dx"; to: away.ux * g.win.width; duration: Math.max(1, Theme.ms(420)); easing.type: Easing.InQuad } NumberAnimation { target: g; property: "dy"; to: away.uy * g.win.width + 60; duration: Math.max(1, Theme.ms(420)); easing.type: Easing.InQuad } }
        PauseAnimation { duration: 1100 }
        ScriptAction { script: { g.dx = 0; g.dy = (g.win.bottom ? 1 : -1) * (g.win.upright ? g.win.height / 2 + 300 : g.win.bar + 40); land.restart() } }
    }
    // a panel that's asked for doesn't wait
    readonly property string panel: win.panel
    onPanelChanged: if (panel !== "" && gone) { away.stop(); g.dx = g.dy = 0; gone = false }
    SequentialAnimation { id: land; NumberAnimation { target: g; property: "dy"; to: 0; duration: Theme.ms(700); easing.type: Easing.OutBounce } ScriptAction { script: g.gone = false } }

    // ---------- pressing it ----------
    function press(on) {
        pressed = on;
        if (on) { took = false; since = Date.now(); if (Extras.on("holdedit")) hold.restart(); if (Extras.on("squish")) { free.stop(); down.restart() } }
        else { if (hold.running && Date.now() - since > hold.interval) hold.triggered(); hold.stop(); if (wide !== 1 || down.running) { down.stop(); free.restart() } }
    }
    Timer { id: hold; interval: 550; onTriggered: { g.took = true; Lumen.panel = "arrange" } }
    ParallelAnimation { id: down; NumberAnimation { target: g; property: g.win.upright ? "tall" : "wide"; to: 1.05; duration: Theme.ms(90); easing.type: Easing.OutQuad } NumberAnimation { target: g; property: g.win.upright ? "wide" : "tall"; to: g.win.attached ? 0.86 : 0.88; duration: Theme.ms(90); easing.type: Easing.OutQuad } }
    ParallelAnimation { id: free; NumberAnimation { target: g; property: "wide"; to: 1; duration: Theme.ms(620); easing.type: Easing.OutElastic; easing.amplitude: 1.2; easing.period: 0.38 } NumberAnimation { target: g; property: "tall"; to: 1; duration: Theme.ms(620); easing.type: Easing.OutElastic; easing.amplitude: 1.2; easing.period: 0.38 } }
}
