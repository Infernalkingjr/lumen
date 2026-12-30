import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Your apps' icons fall down the screen. Pick one up and throw it, two clicks open it, Escape or a click beside them ends it
PanelWindow {
    id: w
    screen: Lumen.focusedScreen()
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"; exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-iconfall"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    readonly property int size: 68
    property var apps: []
    property var things: []          // { x, y, vx, vy, a, va }, the middle of each
    property int tick: 0
    property int held: -1
    property int quiet: 0
    // the list of apps can take a moment the first time it's asked for
    Timer {
        interval: 60; repeat: true; triggeredOnStart: true; running: w.width > 400 && w.height > 200 && !w.apps.length
        onTriggered: {
            const l = DesktopEntries.applications.values.filter(e => e.icon && Quickshell.iconPath(e.icon, true)); for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [l[i], l[j]] = [l[j], l[i]] }
            const own = l.slice(0, 22); w.things = own.map((e, i) => ({ x: 60 + Math.random() * (w.width - 120), y: -60 - i * 90 - Math.random() * 60, vx: Math.random() * 300 - 150, vy: 0, a: Math.random() * 60 - 30, va: Math.random() * 200 - 100 })); w.apps = own;
        }
    }
    function step(dt) {
        const r = size / 2, W = width, H = height, l = things; let most = 0;
        l.forEach((t, i) => {
            if (i !== held) { t.vy += 2600 * dt; t.x += t.vx * dt; t.y += t.vy * dt; t.a += t.va * dt }
            if (t.x < r) { t.x = r; t.vx = Math.abs(t.vx) * 0.6 } if (t.x > W - r) { t.x = W - r; t.vx = -Math.abs(t.vx) * 0.6 }
            if (t.y > H - r) { t.y = H - r; t.vy = Math.abs(t.vy) < 90 ? 0 : -Math.abs(t.vy) * 0.48; t.vx *= 0.97; t.va = t.vx / r * 57.3 }
            if (t.y < r && t.vy < 0) { t.vy = -t.vy * 0.4 }
        });
        // round ones bump into each other, a few times over so a heap stays a heap
        for (let n = 0; n < 4; n++) for (let i = 0; i < l.length; i++) for (let j = i + 1; j < l.length; j++) {
            const a = l[i], b = l[j], dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy) || 0.01, D = size * 0.98; if (d >= D) continue;
            const ux = dx / d, uy = dy / d, p = D - d, fa = i === held ? 0 : j === held ? 1 : 0.5, fb = j === held ? 0 : i === held ? 1 : 0.5;
            a.x -= ux * p * fa; a.y -= uy * p * fa; b.x += ux * p * fb; b.y += uy * p * fb;
            const v = (b.vx - a.vx) * ux + (b.vy - a.vy) * uy; if (v < 0) { const q = v * (v < -120 ? 1.35 : 1); a.vx += ux * q * fa; a.vy += uy * q * fa; b.vx -= ux * q * fb; b.vy -= uy * q * fb }
        }
        for (const t of l) { t.x = Math.max(r, Math.min(W - r, t.x)); if (t.y > H - r) t.y = H - r; if (Math.abs(t.vx) < 6) t.vx = 0; t.va *= 0.985; most = Math.max(most, Math.abs(t.vx), Math.abs(t.vy)) }
        quiet = most < 60 && held < 0 ? quiet + 1 : 0; tick++;
    }
    FrameAnimation { running: w.apps.length > 0 && w.quiet < 40; onTriggered: { const dt = Math.min(0.034, frameTime); w.step(dt / 2); w.step(dt / 2) } }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.28 }
    Item {
        anchors.fill: parent; focus: true; Keys.onEscapePressed: Extras.shut("iconfall")
        MouseArea { anchors.fill: parent; onClicked: Extras.shut("iconfall") }
        Repeater {
            model: w.apps
            Image {
                id: ic
                required property var modelData
                required property int index
                readonly property var t: w.tick >= 0 ? w.things[index] : null
                width: w.size; height: width; x: (w.tick, (t?.x ?? -200) - width / 2); y: (w.tick, (t?.y ?? -200) - height / 2); rotation: (w.tick, t?.a ?? 0)
                source: Quickshell.iconPath(modelData.icon, "application-x-executable"); sourceSize: Qt.size(128, 128); asynchronous: true; smooth: true
                MouseArea {
                    anchors.fill: parent; preventStealing: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property var seen: []
                    onPressed: e => { const p = mapToItem(null, e.x, e.y); w.held = ic.index; w.quiet = 0; seen = [{ x: p.x, y: p.y, t: Date.now() }] }
                    onPositionChanged: e => { if (!pressed) return; const p = mapToItem(null, e.x, e.y), t = w.things[ic.index]; t.x = p.x; t.y = p.y; t.vx = t.vy = 0; seen.push({ x: p.x, y: p.y, t: Date.now() }); seen = seen.slice(-6); w.quiet = 0; w.tick++ }
                    onReleased: { const a = seen[0], b = seen[seen.length - 1], t = w.things[ic.index], s = Math.max(0.016, (Date.now() - a.t) / 1000), lim = v => Math.max(-3200, Math.min(3200, v)); w.held = -1; w.quiet = 0; if (seen.length > 1) { t.vx = lim((b.x - a.x) / s); t.vy = lim((b.y - a.y) / s); t.va = t.vx * 0.4 } }
                    onDoubleClicked: { ic.modelData.execute(); Extras.shut("iconfall") }
                }
            }
        }
    }
}
