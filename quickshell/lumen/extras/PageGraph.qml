import QtQuick
import QtQuick.Layouts
import ".."
import "MathRules.js" as Maths

// Up to three graphs at once. Drag to move, scroll to zoom, point at one to read it
ColumnLayout {
    id: p
    // "x^2; 2x + 1" is two of them
    readonly property var texts: School.graph.split(";").slice(0, 3)
    readonly property var made: texts.map(t => { if (!t.trim()) return { f: null, say: "" }; try { return { f: Maths.graph(t), say: "" } } catch (e) { return { f: null, say: e.say ?? "Can't draw that" } } })
    readonly property var inks: [Theme.accent, Theme.yellow, Theme.green]
    readonly property string problem: made.map(m => m.say).filter(s => s)[0] ?? ""
    function put(i, t) { const l = [0, 1, 2].map(k => k === i ? t.replace(/;/g, "") : texts[k] ?? ""); while (l.length > 1 && !l[l.length - 1].trim()) l.pop(); School.graph = l.join(";") }
    property real cx: 0
    property real cy: 0
    property real unit: 40            // pixels for one
    onMadeChanged: board.requestPaint()
    spacing: 10
    ToolHead { title: "Graph"; about: p.problem || "Drag it, scroll to zoom, point at a line to read it"; warn: p.problem !== ""; PillButton { implicitHeight: 30; icon: "home"; text: "Back to the middle"; visible: p.cx !== 0 || p.cy !== 0 || p.unit !== 40; onClicked: { p.cx = p.cy = 0; p.unit = 40; board.requestPaint() } } }
    RowLayout {
        spacing: 8
        Repeater {
            model: 3
            Entry {
                id: e
                required property int index
                Layout.fillWidth: true; most: 100; size: 14; hint: ["sin(x)", "2x + 1", "|x − 3|"][index]; wrong: !!p.made[index]?.say
                input.leftPadding: 16
                Component.onCompleted: { text = (p.texts[index] ?? "").trim(); if (!index) input.forceActiveFocus() }
                onTyped: t => p.put(index, t)
                Connections { target: School; function onGraphChanged() { const t = p.texts[e.index] ?? ""; if (e.text.replace(/;/g, "").trim() !== t.trim()) e.text = t.trim() } }
                Rectangle { x: 11; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: p.inks[e.index] }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.04); clip: true
        Canvas {
            id: board
            anchors.fill: parent
            property var at: null       // { x, y, ink, zero } under the mouse
            readonly property string look: [Theme.text, Theme.accent, Theme.yellow, Theme.green, width, height].join()
            onLookChanged: requestPaint()
            function px(x) { return width / 2 + (x - p.cx) * p.unit }
            function py(y) { return height / 2 - (y - p.cy) * p.unit }
            function wx(x) { return p.cx + (x - width / 2) / p.unit }
            function wy(y) { return p.cy - (y - height / 2) / p.unit }
            function name(n, step) { const a = Math.abs(n); return a < step / 1e6 ? "0" : a >= 1e6 || a < 1e-4 ? n.toExponential(1) : String(+n.toFixed(Math.max(0, Math.min(8, 1 - Math.floor(Math.log10(step)))))).replace("-", "−") }
            onPaint: {
                const c = getContext("2d"), w = width, h = height; c.reset(); if (!w || !h) return;
                const x0 = wx(0), x1 = wx(w), y0 = wy(h), y1 = wy(0), step = Maths.tick(x1 - x0, w / 70);
                c.font = "11px '" + Theme.font + "'"; c.lineWidth = 1;
                const line = (a, b, d, e, ink) => { c.strokeStyle = ink; c.beginPath(); c.moveTo(a, b); c.lineTo(d, e); c.stroke() };
                const ax = Math.max(0, Math.min(w, px(0))), ay = Math.max(0, Math.min(h, py(0)));
                for (let i = Math.ceil(x0 / step); i * step <= x1; i++) { const x = Math.round(px(i * step)) + 0.5; line(x, 0, x, h, Theme.alpha(Theme.text, i ? 0.07 : 0.4)) }
                for (let i = Math.ceil(y0 / step); i * step <= y1; i++) { const y = Math.round(py(i * step)) + 0.5; line(0, y, w, y, Theme.alpha(Theme.text, i ? 0.07 : 0.4)) }
                c.fillStyle = Theme.subtext; c.textAlign = "center";
                for (let i = Math.ceil(x0 / step); i * step <= x1; i++) if (i) c.fillText(name(i * step, step), px(i * step), Math.min(h - 6, Math.max(14, ay + 15)));
                const left = ax > w - 40; c.textAlign = left ? "right" : "left";
                for (let i = Math.ceil(y0 / step); i * step <= y1; i++) if (i) c.fillText(name(i * step, step), left ? Math.min(w - 6, ax - 6) : Math.max(6, ax + 6), py(i * step) + 4);
                c.lineWidth = 2.4; c.lineJoin = "round"; const most = h * 4;
                p.made.forEach((m, k) => {
                    if (!m.f) return; c.strokeStyle = p.inks[k];
                    for (const l of Maths.lines(m.f, x0, x1, Math.round(w), y1 - y0)) { c.beginPath(); l.forEach((q, i) => { const y = Math.max(-most, Math.min(h + most, py(q[1]))); i ? c.lineTo(px(q[0]), y) : c.moveTo(px(q[0]), y) }); c.stroke() }
                    c.fillStyle = p.inks[k]; for (const z of Maths.zeros(m.f, x0, x1, 400)) { c.beginPath(); c.arc(px(z), py(0), 4, 0, 6.2832); c.fill() }
                });
                if (at) { const x = px(at.x), y = py(at.y); c.fillStyle = p.inks[at.ink]; c.beginPath(); c.arc(x, y, 6, 0, 6.2832); c.fill(); c.strokeStyle = Theme.bg; c.lineWidth = 2; c.stroke() }
            }
        }
        MouseArea {
            anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.CrossCursor
            property point was
            onPressed: e => { was = Qt.point(e.x, e.y); board.at = null }
            onPositionChanged: e => {
                if (pressed) { p.cx -= (e.x - was.x) / p.unit; p.cy += (e.y - was.y) / p.unit; was = Qt.point(e.x, e.y); board.requestPaint(); return }
                let best = null; const x = board.wx(e.x);
                p.made.forEach((m, k) => {
                    if (!m.f) return;
                    const z = Maths.zeros(m.f, board.wx(e.x - 7), board.wx(e.x + 7), 20)[0]; if (z !== undefined && Math.abs(board.py(0) - e.y) < 10) { best = { x: z, y: 0, ink: k, d: -1 }; return }
                    const y = m.f(x), d = Math.abs(board.py(y) - e.y); if (isFinite(y) && d < 40 && (!best || d < best.d)) best = { x: x, y: y, ink: k, d: d };
                });
                board.at = best; board.requestPaint();
            }
            onExited: { board.at = null; board.requestPaint() }
            onWheel: e => { const x = board.wx(e.x), y = board.wy(e.y), u = Math.max(0.0005, Math.min(200000, p.unit * (e.angleDelta.y > 0 ? 1.18 : 1 / 1.18))); p.cx = x - (e.x - width / 2) / u; p.cy = y + (e.y - height / 2) / u; p.unit = u; board.at = null; board.requestPaint() }
        }
        Rectangle {
            visible: board.at !== null; anchors { left: parent.left; bottom: parent.bottom; margins: 12 } width: said.implicitWidth + 24; height: 30; radius: Theme.r(15); color: Theme.bg
            Label { id: said; anchors.centerIn: parent; font.features: { "tnum": 1 }; font.weight: Font.DemiBold; color: board.at ? p.inks[board.at.ink] : Theme.text; text: board.at ? "x = " + Maths.near(board.at.x) + "   y = " + Maths.near(board.at.y) : "" }
        }
    }
}
