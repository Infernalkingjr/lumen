import QtQuick
import Quickshell

// One folder, open. It grows out of its card like a door, and folds into a spine when you go further in.
Item {
    id: room
    required property var flow
    required property string path
    readonly property var me: room
    property var info: ({})                  // name → { name, kind, mt, size, link }
    property var where: ({})                 // in the Trash: name → [where it is, where it was]
    property var names: []
    property var rows: []
    property int rev: 0
    property string error: ""
    property bool filled: false
    property var held: null                  // came in while the door was still opening
    readonly property color hue: flow.hue(path)
    readonly property bool now: flow.room === room
    readonly property int cols: grid.cols
    readonly property alias scroll: grid.contentY
    width: parent.width; height: parent.height
    property real fx: 0; property real fy: 0; property real fw: width; property real fh: height
    property real t: 1                       // 0 at the card or the spine, 1 open
    property bool gone: false

    function enter(out, card) {
        if (out) { fx = -flow.spineW; fy = 0; fw = flow.spineW; fh = height }
        else if (card) { const r = card.mapToItem(room, 0, 0, card.width, card.height); fx = r.x; fy = r.y; fw = r.width; fh = r.height }
        else { fx = width * 0.2; fy = height * 0.2; fw = width * 0.6; fh = height * 0.6 }
        t = 0; move.from = 0; move.to = 1; move.start();
    }
    function fold() { gone = true; const a = flow.spineW; fx = -a; fy = 0; fw = a; fh = height; move.from = 1; move.to = 0; move.start() }
    function leave(name) {   // back into its card in the folder above
        gone = true; fx = width * 0.3; fy = height * 0.3; fw = width * 0.25; fh = height * 0.25;
        const c = flow.room?.cardOf(name); if (c) { const r = c.mapToItem(room, 0, 0, c.width, c.height); fx = r.x; fy = r.y; fw = r.width; fh = r.height }
        move.from = 1; move.to = 0; move.start();
    }
    NumberAnimation { id: move; target: room; property: "t"; duration: 300; easing.type: Easing.InOutCubic
                      onFinished: if (room.gone) room.destroy() }
    onTChanged: if (held && t > 0.55) { const h = held; held = null; take(h, false) }
    Connections { target: room.flow; enabled: !room.gone
                  function onFilterChanged() { room.arrange() } function onSortChanged() { room.arrange(true) } function onZoomChanged() { if (room.flow.cursor) Qt.callLater(room.see, room.flow.cursor) } }

    function keep() { const f = flow; if (!f.seen[path]) f.seen[path] = { rows: rows, places: where, error: error, at: 0 } }
    function take(s, old) {
        if (!old && t < 0.55 && !filled) { held = s; return }
        const i = Object.assign({}, info);
        for (const r of s.rows) i[r[0]] = { name: r[0], kind: r[1], mt: r[2], size: r[3], link: r[4], key: r[0].toLowerCase().replace(/\d+/g, d => d.padStart(12, "0")) };
        info = i; rows = s.rows.map(r => r[0]); where = s.places ?? {}; error = s.error; const first = !filled; filled = true; rev++;
        arrange(); if (first && s.at) grid.contentY = s.at;
        const p = {}; let lost = false; for (const n in flow.picked) if (rows.indexOf(n) >= 0) p[n] = true; else lost = true; if (lost) flow.picked = p;
        flow.settled();
    }
    function arrange(fresh) {
        const f = flow.filter.toLowerCase(), s = flow.sort, i = info;
        const l = rows.filter(n => !f || i[n].name.toLowerCase().indexOf(f) >= 0);
        const by = (a, b) => a.key < b.key ? -1 : a.key > b.key ? 1 : 0;
        l.sort((x, y) => { const a = i[x], b = i[y]; if ((a.kind === "d") !== (b.kind === "d")) return a.kind === "d" ? -1 : 1;
            if (flow.bin || s === "new") return b.mt - a.mt || by(a, b); if (s === "size" && a.kind !== "d") return b.size - a.size || by(a, b); if (s === "kind" && a.kind !== b.kind) return a.kind < b.kind ? -1 : 1; return by(a, b) });
        const at = grid.contentY; if (l.length > 700 && fresh) model.values = [];    // working out what moved would take longer than starting again
        names = l; model.values = l; if (!f && at < grid.contentHeight) grid.contentY = Math.max(0, Math.min(at, grid.contentHeight - grid.height));
        if (f && l.length && flow.names.length) flow.picked = {};
    }
    function cardOf(n) { const i = names.indexOf(n); return i < 0 ? null : grid.itemAtIndex(i) }
    function see(n) { const i = names.indexOf(n); if (i >= 0) { grid.forceLayout(); grid.positionViewAtIndex(i, GridView.Contain) } }

    // the door itself
    Rectangle {
        id: door
        x: room.fx * (1 - room.t); y: room.fy * (1 - room.t)
        width: room.fw + (room.width - room.fw) * room.t; height: room.fh + (room.height - room.fh) * room.t
        radius: 16 + 14 * room.t; antialiasing: true
        color: Look.alpha(Look.mix(Look.surface, room.hue, 0.24 - 0.15 * room.t), Look.dark ? 0.96 : 0.98)
        border.width: 1; border.color: Look.alpha(room.hue, 0.28)
        opacity: room.gone && room.fw > 60 ? Math.min(1, room.t * 3) : 1
        clip: room.t < 1

        Item {
            id: inner
            width: room.width; height: room.height
            scale: door.width / Math.max(1, room.width); transformOrigin: Item.TopLeft
            opacity: Math.max(0, room.t * 1.8 - 0.8); visible: opacity > 0; enabled: room.now && room.t > 0.9

            Text {
                id: title
                x: 28; y: 20; width: Math.min(implicitWidth, parent.width - 520); elide: Text.ElideMiddle
                text: room.flow.base(room.path); textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 28; weight: Font.Bold }
            }
            Text {
                anchors { left: title.right; leftMargin: 14; baseline: title.baseline }
                readonly property var l: room.flow.names
                text: { room.rev; if (!room.filled || !room.now) return ""; if (!l.length) return room.flow.things(room.names.length); let s = 0, d = 0; for (const n of l) { const i = room.info[n]; if (i?.kind === "d") d++; else s += i?.size ?? 0 } return l.length + " picked" + (s ? ", " + room.flow.size(s) + (d ? " without the folders" : "") : "") }
                color: l.length ? Look.mix(Look.surface, room.hue, 0.9) : Look.subtext; font { family: Look.font; pixelSize: 14; weight: l.length ? Font.DemiBold : Font.Normal }
            }
            Row {
                anchors { right: parent.right; rightMargin: 22; top: parent.top; topMargin: 22 }
                spacing: 4
                Repeater {
                    model: room.flow.bin ? [] : [["name", "Name"], ["new", "Newest"], ["size", "Size"], ["kind", "Kind"]]
                    Rectangle {
                        id: by_
                        required property var modelData
                        readonly property bool on: room.flow.sort === modelData[0]
                        width: byText.implicitWidth + 22; height: 32; radius: 16; color: on ? Look.alpha(room.hue, 0.24) : byHover.hovered ? Look.alpha(Look.text, 0.08) : "transparent"
                        Text { id: byText; anchors.centerIn: parent; text: by_.modelData[1]; color: by_.on ? Look.text : Look.subtext; font { family: Look.font; pixelSize: 13; weight: by_.on ? Font.DemiBold : Font.Normal } }
                        HoverHandler { id: byHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { room.flow.sort = by_.modelData[0]; room.flow.forceActiveFocus() } }
                    }
                }
                Item { width: 10; height: 1 }
                Repeater {
                    model: [["remove", -1], ["add", 1]]
                    Rectangle {
                        id: z_
                        required property var modelData
                        width: 32; height: 32; radius: 16; color: zHover.hovered ? Look.alpha(Look.text, 0.1) : "transparent"
                        Icon { anchors.centerIn: parent; name: z_.modelData[0]; size: 19; color: Look.subtext }
                        HoverHandler { id: zHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: room.flow.zoom = Math.max(0, Math.min(3, room.flow.zoom + z_.modelData[1])) }
                    }
                }
            }

            // the empty part: click to let go, drag to pick many, right-click for the wheel
            MouseArea {
                id: floor
                anchors { fill: grid; leftMargin: -20; rightMargin: -20 }
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real sx; property real sy; property bool boxed: false; property var had: ({})
                onPressed: e => { room.flow.forceActiveFocus(); room.flow.renaming = "";
                    if (e.button === Qt.RightButton) { room.flow.picked = {}; room.flow.cursor = ""; room.flow.spin(floor, e.x, e.y); return }
                    sx = e.x; sy = e.y + grid.contentY; had = e.modifiers & Qt.ControlModifier ? room.flow.picked : {}; if (!(e.modifiers & Qt.ControlModifier)) { room.flow.picked = {}; room.flow.cursor = "" } }
                onPositionChanged: e => {
                    if (pressedButtons & Qt.RightButton) { const p = mapToItem(room.flow, e.x, e.y); room.flow.ring.aim(p.x, p.y); return }
                    const y = e.y + grid.contentY; if (!boxed && Math.hypot(e.x - sx, y - sy) < 8) return; boxed = true;
                    lasso.x = Math.min(sx, e.x) - 20; lasso.y = Math.min(sy, y) - grid.contentY + grid.y; lasso.width = Math.abs(e.x - sx); lasso.height = Math.abs(y - sy);
                    const p = Object.assign({}, had), cw = grid.cellWidth, ch = grid.cellHeight, x0 = Math.min(sx, e.x) - 20, x1 = x0 + lasso.width, y0 = Math.min(sy, y) - grid.originY, y1 = y0 + lasso.height;
                    for (let r = Math.max(0, Math.floor(y0 / ch)); r <= Math.floor(y1 / ch); r++) for (let c = Math.max(0, Math.floor((x0 + 6) / cw)); c <= Math.min(grid.cols - 1, Math.floor((x1 - 6) / cw)); c++) { const n = room.names[r * grid.cols + c]; if (n) p[n] = true }
                    room.flow.picked = p;
                }
                onReleased: e => { if (e.button === Qt.RightButton) room.flow.ring.let_(); boxed = false; const l = room.flow.names; if (l.length) { room.flow.cursor = l[0]; room.flow.anchorName = l[0] } }
                onCanceled: boxed = false
            }
            DropArea { id: floorDrop; anchors.fill: grid; onDropped: e => { if (!room.flow.carried.length) room.flow.dropped(e, room.path) } }

            GridView {
                id: grid
                anchors { fill: parent; leftMargin: 20; rightMargin: 20; topMargin: 72; bottomMargin: 12 }
                readonly property bool lines: room.flow.zoom === 0
                readonly property int cols: Math.max(1, Math.floor(width / (lines ? 400 : [0, 138, 194, 280][room.flow.zoom])))
                cellWidth: Math.floor(width / cols); cellHeight: lines ? 42 : Math.round((cellWidth - 20) / 1.6) + (room.flow.zoom === 1 ? 44 : 58)
                clip: true; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 300; bottomMargin: room.flow.pocket.length ? 90 : 16
                model: ScriptModel { id: model }
                delegate: Card { flow: me.flow; room: me; width: grid.cellWidth; height: grid.cellHeight }
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 } NumberAnimation { property: "scale"; from: 0.86; to: 1; duration: 200; easing.type: Easing.OutCubic } }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 130 } NumberAnimation { property: "scale"; to: 0.7; duration: 150 } }
                displaced: Transition { NumberAnimation { properties: "x,y"; duration: 230; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 120 } }
                move: Transition { NumberAnimation { properties: "x,y"; duration: 230; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 120 } }
            }
            WheelHandler { acceptedModifiers: Qt.ControlModifier; property real sum: 0; onWheel: e => { sum += e.angleDelta.y; if (Math.abs(sum) >= 110) { room.flow.zoom = Math.max(0, Math.min(3, room.flow.zoom + (sum > 0 ? 1 : -1))); sum = 0 } } }
            Rectangle {   // how far down
                visible: grid.contentHeight > grid.height + 20; anchors { right: parent.right; rightMargin: 7 } width: 5; radius: 2.5; color: Look.alpha(Look.text, 0.22)
                height: Math.max(36, grid.height * grid.height / Math.max(1, grid.contentHeight)); y: grid.y + (grid.height - height) * Math.min(1, Math.max(0, (grid.contentY - grid.originY) / Math.max(1, grid.contentHeight - grid.height)))
            }
            Rectangle { id: lasso; visible: floor.boxed; radius: 8; color: Look.alpha(room.hue, 0.16); border.width: 1.5; border.color: room.hue; transform: Translate { x: 20 } }
            Text {
                visible: room.filled && !room.names.length && !room.flow.filter; anchors.centerIn: grid
                text: room.error === "closed" ? "You're not allowed to look in here" : room.flow.bin ? "The Trash is empty" : "Nothing in here"; color: Look.muted; font { family: Look.font; pixelSize: 17 }
            }
        }
        Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 3; border.color: Look.accent; visible: floorDrop.containsDrag && !room.flow.carried.length }
    }
}
