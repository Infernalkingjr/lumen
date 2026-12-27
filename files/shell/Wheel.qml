import QtQuick

// The actions, in a ring around the mouse. Hold the right button and flick towards one, or click and take your time.
Item {
    id: w
    property bool open: false
    property var list: []
    property int at: -1
    property real cx: 0
    property real cy: 0
    readonly property real ring: 96
    signal shutDown()
    visible: spread > 0.01
    property real spread: open ? 1 : 0
    Behavior on spread { NumberAnimation { duration: w.open ? 230 : 110; easing.type: w.open ? Easing.OutBack : Easing.OutCubic } }
    function show(x, y, l) { list = l; at = -1; cx = Math.max(150, Math.min(width - 150, x)); cy = Math.max(150, Math.min(height - 150, y)); ox = x; oy = y; open = true }
    property real ox: 0
    property real oy: 0
    function shut() { if (!open) return; open = false; shutDown() }
    function aim(x, y, loose) {
        if (!open) return;
        const dx = x - (loose ? cx : ox), dy = y - (loose ? cy : oy), r = Math.hypot(dx, dy);
        at = r < 34 || (loose && r > 190) ? -1 : Math.round((Math.atan2(dx, -dy) / (2 * Math.PI) + 1) * list.length) % list.length;
    }
    function let_() { if (open && at >= 0) take() }
    function take() { const i = list[at]; open = false; if (i) i.f(); shutDown() }

    MouseArea {
        anchors.fill: parent; enabled: w.open; hoverEnabled: true; acceptedButtons: Qt.AllButtons
        onPositionChanged: e => w.aim(e.x, e.y, true)
        onPressed: e => { w.aim(e.x, e.y, true); if (w.at >= 0) w.take(); else w.shut() }
        onWheel: e => { w.shut(); e.accepted = true }
    }
    Rectangle { anchors.fill: parent; color: Look.alpha(Look.bg, 0.35 * Math.min(1, w.spread)) }
    Rectangle {
        x: w.cx - width / 2; y: w.cy - height / 2; width: 88; height: 88; radius: 44; scale: w.spread; color: Look.surface
        Text { anchors.centerIn: parent; width: 78; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: w.list[w.at]?.t ?? (w.list.length ? "" : ""); color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } }
    }
    Repeater {
        model: w.list.length
        Rectangle {
            id: b
            required property int index
            readonly property real a: index / w.list.length * 2 * Math.PI
            readonly property bool on: w.at === index
            width: 56; height: 56; radius: 28
            x: w.cx + Math.sin(a) * w.ring * w.spread * (on ? 1.09 : 1) - 28; y: w.cy - Math.cos(a) * w.ring * w.spread * (on ? 1.09 : 1) - 28
            scale: Math.min(1.1, w.spread) * (on ? 1.14 : 1); color: on ? Look.accent : Look.surface2
            border.width: on ? 0 : 1; border.color: Look.alpha(Look.text, 0.14)
            Behavior on scale { enabled: w.open && w.spread === 1; NumberAnimation { duration: 90 } }
            Icon { anchors.centerIn: parent; name: w.list[b.index]?.i ?? ""; size: 24; color: b.on ? Look.accentFg : Look.text }
        }
    }
}
