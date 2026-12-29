import QtQuick
import QtQuick.Effects
import ".."

// A small whiteboard. Every line is kept as its points, so it's sharp again after a restart
Item {
    id: w
    readonly property var pens: ["#23262e", "#d23b3b", "#2566cf", "#1f8a4c"]
    property int pen: 0              // -1 is the sponge
    property var lines: []           // [{ pen, at: [x, y, x, y, …] }]
    implicitWidth: 336; implicitHeight: 250
    Kept { id: kept; name: "whiteboard"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j)) { w.lines = j.filter(l => Array.isArray(l?.at) && l.at.length <= 4000 && l.at.every(Number.isFinite) && (l.pen === -1 || w.pens[l.pen])).slice(0, 600); board.requestPaint() } } }
    function keep() { kept.keep(lines) }
    Rectangle {
        anchors.fill: parent; radius: 10; color: "#b9bec6"; antialiasing: true
        gradient: Gradient { GradientStop { position: 0; color: "#d9dde2" } GradientStop { position: 0.5; color: "#aab0b9" } GradientStop { position: 1; color: "#c6cbd2" } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.4; shadowBlur: 0.8; shadowVerticalOffset: 5 }
        Rectangle { anchors { fill: parent; margins: 8; bottomMargin: 34 } radius: 4; gradient: Gradient { GradientStop { position: 0; color: "#f3f5f7" } GradientStop { position: 1; color: "#fdfdfc" } } }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 } height: 20; radius: 4; color: "#9aa1ab"; Rectangle { width: parent.width; height: 4; radius: 2; color: "#7f8691" } }
    }
    Canvas {
        id: board
        x: 8; y: 8; width: 320; height: 208
        property var now: null
        function draw(c, l, from) {
            c.lineCap = "round"; c.lineJoin = "round"; c.globalCompositeOperation = l.pen < 0 ? "destination-out" : "source-over"; c.lineWidth = l.pen < 0 ? 22 : 3; c.strokeStyle = w.pens[l.pen] ?? "#000000"; c.beginPath();
            const p = l.at, s = Math.max(0, from); c.moveTo(p[s], p[s + 1]); if (p.length <= s + 2) c.lineTo(p[s] + 0.1, p[s + 1]);
            for (let i = s + 2; i < p.length - 2; i += 2) c.quadraticCurveTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2);
            if (p.length > s + 2) c.lineTo(p[p.length - 2], p[p.length - 1]);
            c.stroke();
        }
        onPaint: { const c = getContext("2d"); c.reset(); for (const l of w.lines) draw(c, l, 0); if (now) draw(c, now, 0) }
        MouseArea {
            anchors.fill: parent; preventStealing: true; cursorShape: Qt.CrossCursor
            onPressed: e => { board.now = { pen: w.pen, at: [Math.round(e.x), Math.round(e.y)] }; board.requestPaint() }
            onPositionChanged: e => { const l = board.now; if (!l || l.at.length >= 4000) return; const x = Math.round(Math.max(0, Math.min(width, e.x))), y = Math.round(Math.max(0, Math.min(height, e.y))), n = l.at.length; if (Math.hypot(x - l.at[n - 2], y - l.at[n - 1]) < 2) return; l.at.push(x, y); board.requestPaint() }
            onReleased: { if (board.now) { w.lines = [...w.lines, board.now].slice(-600); board.now = null; w.keep() } }
        }
    }
    // pens and a sponge in the tray
    Row {
        x: 18; y: 219; spacing: 9
        Repeater {
            model: w.pens.length
            Rectangle { id: p; required property int index; width: 40; height: 9; radius: 4.5; y: w.pen === index ? -3 : 1; color: "#f4f5f6"; border.width: 1; border.color: "#55000000"; Rectangle { width: 13; height: parent.height; radius: 4.5; color: w.pens[p.index] } Rectangle { anchors.right: parent.right; width: 5; height: parent.height; radius: 2; color: w.pens[p.index] } MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: w.pen = p.index } Behavior on y { NumberAnimation { duration: Theme.ms(120) } } }
        }
        Rectangle { width: 38; height: 13; radius: 3; y: w.pen === -1 ? -5 : -1; color: "#e9c45b"; Rectangle { width: parent.width; height: 5; radius: 2; color: "#4a4f58" } MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: w.pen = -1 } Behavior on y { NumberAnimation { duration: Theme.ms(120) } } }
    }
    Label { anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 12 } visible: w.lines.length > 0; text: "Wipe"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "#2b3038"; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: { w.lines = []; board.requestPaint(); w.keep() } } }
}
