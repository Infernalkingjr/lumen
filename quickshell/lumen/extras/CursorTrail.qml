import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Something behind the pointer while it moves. Hyprland says where it is, and only while it moves; the rest of the time there's nothing here
Scope {
    id: t
    readonly property bool on: !LowPower.on && !Game.on && !Sys.locked && Theme.ms(100) > 0
    readonly property string look: Extras.opt("cursortrail", "look")
    readonly property string stop: "if _lumen_trail then _lumen_trail:set_enabled(false) _lumen_trail = nil end "
    readonly property string start: stop + `local lx, ly = -1, -1
        _lumen_trail = hl.timer(function() local p = hl.get_cursor_pos() if not p then return end local x, y = math.floor(p.x), math.floor(p.y)
            if x ~= lx or y ~= ly then if lx ~= -1 then hl.dispatch(hl.dsp.event("lumen:trail:" .. x .. "," .. y)) end lx = x ly = y end end, { timeout = 16, type = "repeat" })`
    onOnChanged: Binds.run(on ? start : stop)
    Component.onCompleted: if (on) Binds.run(start)
    Component.onDestruction: Binds.run(stop)
    property var path: []            // newest last: { x, y, t }
    property bool moving: false
    Connections {
        target: Binds
        function onReloaded() { if (t.on) Binds.run(t.start) }
        function onTold(what, rest) { if (what !== "trail" || !t.on) return; const m = /^(-?\d+),(-?\d+)$/.exec(rest); if (!m) return; t.path.push({ x: +m[1], y: +m[2], t: Date.now() }); if (t.path.length > 60) t.path.shift(); t.moving = true }
    }
    LazyLoader {
        active: t.moving
        Overlay {
            id: o
            readonly property var last: t.path[t.path.length - 1]
            screen: Quickshell.screens.find(s => last && last.x >= s.x && last.x < s.x + s.width && last.y >= s.y && last.y < s.y + s.height) ?? Lumen.focusedScreen()
            readonly property int many: t.look === "comet" ? 34 : 16
            readonly property int long: t.look === "comet" ? 260 : 620
            property var spots: []
            FrameAnimation {
                running: true
                onTriggered: {
                    const now = Date.now(), p = t.path; while (p.length && now - p[0].t > o.long) p.shift();
                    if (!p.length) { t.moving = false; return }
                    // evenly along the way it went, newest first
                    const sx = o.screen?.x ?? 0, sy = o.screen?.y ?? 0, out = []; let i = p.length - 1;
                    for (let k = 0; k < o.many; k++) { const at = now - k / o.many * o.long; while (i > 0 && p[i - 1].t >= at) i--; const b = p[i], a = p[i - 1]; if (!a || b.t < at) { if (b.t < at && k === 0) { out.push({ x: b.x - sx, y: b.y - sy, on: true }); continue } out.push(b.t < at ? { x: b.x - sx, y: b.y - sy, on: false } : null); continue } const f = b.t === a.t ? 1 : (at - a.t) / (b.t - a.t); out.push({ x: a.x + (b.x - a.x) * f - sx, y: a.y + (b.y - a.y) * f - sy, on: true }) }
                    o.spots = out;
                }
            }
            Repeater {
                model: o.many
                Rectangle {
                    id: d
                    required property int index
                    readonly property var s: o.spots[index] ?? null
                    readonly property real f: 1 - index / o.many
                    readonly property real n: ((index * 0.618) % 1) - 0.5
                    visible: s !== null && s.on
                    width: t.look === "comet" ? 13 * f + 1 : t.look === "bubbles" ? 8 + 12 * (1 - f) : 9 * f + 2; height: width; radius: t.look === "pixels" ? 0 : width / 2; antialiasing: t.look !== "pixels"
                    x: (s?.x ?? 0) - width / 2 + (t.look === "comet" ? 0 : n * 34 * (1 - f)); y: (s?.y ?? 0) - height / 2 + (t.look === "bubbles" ? -50 : t.look === "pixels" ? 46 : 0) * (1 - f) * (1 - f)
                    color: t.look === "bubbles" ? "transparent" : t.look === "pixels" ? [Theme.accent, Theme.yellow, Theme.green, Theme.red][index % 4] : Theme.mix(Theme.accent2, Theme.accent, f)
                    border.width: t.look === "bubbles" ? 1.6 : 0; border.color: Theme.accent; opacity: t.look === "comet" ? 0.75 * f : f
                }
            }
        }
    }
}
