import QtQuick
import Quickshell
import ".."

// Draw on the wallpaper, and it stays there. The pencil in the corner starts and stops it
Item {
    id: d
    property var win
    readonly property int level: 4
    readonly property bool mine: win.modelData === Quickshell.screens[0]     // one drawing, on the first screen
    visible: mine
    property bool on: false
    property var lines: []           // { c: colour name or "#rrggbb", w: how wide, p: [x, y, …] } in thousandths of the height
    property var gone: []
    property var now: null
    property string ink: "text"
    property real wide: 6
    readonly property var inks: ["text", "accent", "red", "yellow", "green", "blue"]
    function put(l) { lines = l; kept.keep({ lines: l }); all.requestPaint() }
    Kept { id: kept; name: "walldraw"; onRead: s => {
        const j = JSON.parse(s); if (!Array.isArray(j?.lines)) return;
        d.lines = j.lines.filter(l => l && d.inks.includes(l.c) && l.w > 0 && l.w < 100 && Array.isArray(l.p) && l.p.length > 1 && l.p.length < 9000 && l.p.every(n => typeof n === "number" && isFinite(n))).slice(-600); all.requestPaint();
    } }
    function stroke(c, l, from) {
        const u = height / 1000, p = l.p, q = Math.max(0, (from ?? 0) - 4); c.strokeStyle = Theme[l.c]; c.fillStyle = Theme[l.c]; c.lineWidth = l.w * u; c.lineCap = "round"; c.lineJoin = "round";
        if (p.length < 4) { c.beginPath(); c.arc(p[0] * u, p[1] * u, l.w * u / 2, 0, 7); c.fill(); return }
        c.beginPath(); c.moveTo(p[q] * u, p[q + 1] * u); for (let i = q + 2; i < p.length - 2; i += 2) c.quadraticCurveTo(p[i] * u, p[i + 1] * u, (p[i] + p[i + 2]) / 2 * u, (p[i + 1] + p[i + 3]) / 2 * u); c.lineTo(p[p.length - 2] * u, p[p.length - 1] * u); c.stroke();
    }
    Canvas { id: all; anchors.fill: parent; onPaint: { const c = getContext("2d"); c.reset(); for (const l of d.lines) d.stroke(c, l) } onWidthChanged: requestPaint(); Connections { target: Theme; function onAccentChanged() { all.requestPaint() } function onTextChanged() { all.requestPaint() } } }
    Canvas { id: fresh; anchors.fill: parent; property bool clean: false; property int at: 0; onPaint: { const c = getContext("2d"); if (clean) { c.reset(); clean = false; at = 0 } if (d.now) { d.stroke(c, d.now, at); at = d.now.p.length - 2 } } }
    MouseArea {
        anchors.fill: parent; enabled: d.on; visible: d.on; preventStealing: true; cursorShape: Qt.CrossCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
        readonly property real u: d.height / 1000
        property bool rub: false
        function wipe(e) { const x = e.x / u, y = e.y / u, l = d.lines.filter(l => { for (let i = 0; i < l.p.length; i += 2) if (Math.hypot(l.p[i] - x, l.p[i + 1] - y) < l.w / 2 + 14) return false; return true }); if (l.length !== d.lines.length) { d.gone = []; d.put(l) } }
        onPressed: e => { rub = e.button === Qt.RightButton || d.ink === ""; if (rub) { wipe(e); return } d.now = { c: d.ink, w: d.wide, p: [Math.round(e.x / u * 10) / 10, Math.round(e.y / u * 10) / 10] }; fresh.clean = true; fresh.requestPaint() }
        onPositionChanged: e => { if (!pressed) return; if (rub) { wipe(e); return } const p = d.now?.p; if (!p || p.length > 8000) return; const x = Math.round(e.x / u * 10) / 10, y = Math.round(e.y / u * 10) / 10; if (Math.hypot(x - p[p.length - 2], y - p[p.length - 1]) < 1.6) return; p.push(x, y); fresh.requestPaint() }
        onReleased: { if (!d.now) return; const l = d.now; d.now = null; d.gone = []; d.put([...d.lines, l].slice(-600)); wipeFresh.restart() }
        Timer { id: wipeFresh; interval: 80; onTriggered: if (!d.now) { fresh.clean = true; fresh.requestPaint() } }
    }
    Rectangle {
        anchors { right: parent.right; bottom: parent.bottom; margins: 22 } width: row.implicitWidth + 12; height: 44; radius: Theme.r(22); color: Theme.alpha(Theme.bg, d.on || over.hovered ? 0.94 : 0.5); opacity: d.on || over.hovered ? 1 : 0.6
        HoverHandler { id: over }
        MouseArea { anchors.fill: parent; enabled: d.on }
        Row {
            id: row
            anchors.centerIn: parent; spacing: 2
            Repeater { model: d.on ? d.inks : []; Item { id: pot; required property string modelData; width: 32; height: 32; Rectangle { anchors.centerIn: parent; width: d.ink === pot.modelData ? 24 : 18; height: width; radius: Theme.r(width / 2); color: Theme[pot.modelData]; border.width: d.ink === pot.modelData ? 3 : 0; border.color: Theme.overlay } TapHandler { onTapped: d.ink = pot.modelData } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            Repeater { model: d.on ? [3, 6, 14] : []; Item { id: tip; required property int modelData; width: 30; height: 32; Rectangle { anchors.centerIn: parent; width: 5 + tip.modelData; height: width; radius: width / 2; color: d.wide === tip.modelData ? Theme.text : Theme.muted } TapHandler { onTapped: d.wide = tip.modelData } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            IconButton { visible: d.on; implicitWidth: 32; implicitHeight: 32; icon: "ink_eraser"; active: d.ink === ""; onClicked: d.ink = d.ink === "" ? "text" : "" }
            IconButton { visible: d.on; implicitWidth: 32; implicitHeight: 32; icon: "undo"; onClicked: if (d.gone.length) { d.put(d.gone); d.gone = [] } else if (d.lines.length) d.put(d.lines.slice(0, -1)) }
            IconButton { visible: d.on; implicitWidth: 32; implicitHeight: 32; icon: "delete"; onClicked: if (d.lines.length) { d.gone = d.lines; d.put([]) } }
            IconButton { implicitWidth: 32; implicitHeight: 32; icon: d.on ? "check" : "draw"; iconColor: d.on ? Theme.accent : Theme.text; onClicked: d.on = !d.on }
        }
    }
}
