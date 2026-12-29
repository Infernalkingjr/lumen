import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// See Draw.qml. Everything lies on one layer over the screen.
PanelWindow {
    id: win
    screen: Draw.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lumen-draw"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property rect area: Qt.rect(0, 0, 0, 0)
    readonly property bool picked: area.width > 0
    property var marks: []           // { kind, points: [[x, y]...], colour, size, text, n }
    property var undone: []
    property var now: null           // the one being drawn
    property string tool: "arrow"
    property int colour: 0
    property int size: 1
    property bool saving: false
    readonly property var colours: ["#ff3b30", "#ffcc00", "#34c759", "#0a84ff", "#ffffff", "#000000"]
    readonly property var tools: [{ id: "arrow", icon: "north_east", key: "A" }, { id: "box", icon: "rectangle", key: "B" }, { id: "round", icon: "circle", key: "O" }, { id: "pen", icon: "draw", key: "P" }, { id: "marker", icon: "ink_highlighter", key: "H" },
                                  { id: "blur", icon: "blur_on", key: "X" }, { id: "text", icon: "title", key: "T" }, { id: "step", icon: "looks_one", key: "N" }]
    readonly property var target: hov.hovered && !picked ? Draw.wins.find(w => hov.point.position.x >= w.x && hov.point.position.x < w.x + w.w && hov.point.position.y >= w.y && hov.point.position.y < w.y + w.h) ?? null : null
    function span(a, b) { return Qt.rect(Math.min(a[0], b[0]), Math.min(a[1], b[1]), Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1])) }
    function inside(r) { const x = Math.max(0, Math.round(r.x)), y = Math.max(0, Math.round(r.y)); return Qt.rect(x, y, Math.min(win.width, Math.round(r.x + r.width)) - x, Math.min(win.height, Math.round(r.y + r.height)) - y) }
    function put(m) { marks = [...marks, m]; undone = [] }
    function back() { if (typing.visible) { typing.close(); return } if (marks.length) { undone = [...undone, marks[marks.length - 1]]; marks = marks.slice(0, -1) } else area = Qt.rect(0, 0, 0, 0) }
    function again() { if (undone.length) { marks = [...marks, undone[undone.length - 1]]; undone = undone.slice(0, -1) } }
    function finish(save) {
        if (saving) return;
        typing.keep();
        if (!picked) area = Qt.rect(0, 0, width, height);
        saving = true; const s = still.sourceSize.width / win.width;
        Qt.callLater(() => { if (!stage.grabToImage(r => Draw.done(r, save), Qt.size(Math.round(area.width * s), Math.round(area.height * s)))) Draw.stop() });
    }

    component Mark: Item {
        id: mk
        property var m
        readonly property var p: m?.points ?? [[0, 0]]
        readonly property var a: p[0]
        readonly property var b: p[p.length - 1]
        readonly property rect r: win.span(a, b)
        readonly property real w: [3, 5, 9][m?.size ?? 1]
        readonly property color c: m?.colour ?? "red"
        readonly property string kind: m?.kind ?? ""
        anchors.fill: parent
        Rectangle { visible: mk.kind === "box"; x: mk.r.x; y: mk.r.y; width: mk.r.width; height: mk.r.height; color: "transparent"; radius: 6; border.width: mk.w; border.color: mk.c }
        // a tiny copy of the screen, where every dot is the average of a big block, stretched out again. It's solid, and
        // what was there can't be read or worked out from it
        Item {
            visible: mk.kind === "blur"
            x: mk.r.x; y: mk.r.y; width: mk.r.width; height: mk.r.height; clip: true
            Rectangle { anchors.fill: parent; color: "#808080" }
            Image { visible: mk.kind === "blur"; source: visible ? Draw.picture : ""; cache: false; asynchronous: false; smooth: true; x: -mk.r.x; y: -mk.r.y; width: win.width; height: win.height; fillMode: Image.Stretch; sourceSize: Qt.size(Math.round(win.width / 22), Math.round(win.height / 22)) }
        }
        Shape {
            visible: ["arrow", "pen", "marker", "round"].includes(mk.kind)
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: mk.kind === "marker" ? 0.42 : 1
            ShapePath {
                strokeColor: mk.kind === "round" ? "transparent" : mk.c; strokeWidth: mk.kind === "marker" ? mk.w * 4 : mk.w; fillColor: "transparent"; capStyle: mk.kind === "marker" ? ShapePath.FlatCap : ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathPolyline { path: mk.kind === "arrow" ? [Qt.point(mk.a[0], mk.a[1]), Qt.point(head.bx, head.by)] : mk.kind === "round" ? [] : mk.p.map(q => Qt.point(q[0], q[1])) }
            }
            ShapePath {     // the arrow's head
                id: head
                readonly property real t: Math.atan2(mk.b[1] - mk.a[1], mk.b[0] - mk.a[0])
                readonly property real l: Math.min(mk.w * 4.5 + 6, Math.hypot(mk.b[0] - mk.a[0], mk.b[1] - mk.a[1]))
                readonly property real bx: mk.b[0] - l * 0.75 * Math.cos(t)
                readonly property real by: mk.b[1] - l * 0.75 * Math.sin(t)
                strokeColor: "transparent"; fillColor: mk.kind === "arrow" ? mk.c : "transparent"
                PathPolyline { path: [0, 2.62, -2.62, 0].map(d => d === 0 ? Qt.point(mk.b[0], mk.b[1]) : Qt.point(mk.b[0] + head.l * Math.cos(head.t + d), mk.b[1] + head.l * Math.sin(head.t + d))) }
            }
            ShapePath {
                strokeColor: mk.kind === "round" ? mk.c : "transparent"; strokeWidth: mk.w; fillColor: "transparent"
                PathAngleArc { centerX: mk.r.x + mk.r.width / 2; centerY: mk.r.y + mk.r.height / 2; radiusX: Math.max(1, mk.r.width / 2); radiusY: Math.max(1, mk.r.height / 2); startAngle: 0; sweepAngle: 360 }
            }
        }
        Text { visible: mk.kind === "text"; x: mk.a[0]; y: mk.a[1]; text: mk.m?.text ?? ""; textFormat: Text.PlainText; color: mk.c; font.family: Theme.font; font.weight: Font.Bold; font.pixelSize: [18, 26, 40][mk.m?.size ?? 1]
               style: Text.Outline; styleColor: Theme.alpha(mk.c.hslLightness > 0.6 ? "#000000" : "#ffffff", 0.55) }
        Rectangle {
            visible: mk.kind === "step"
            readonly property int d: [26, 34, 48][mk.m?.size ?? 1]
            x: mk.a[0] - d / 2; y: mk.a[1] - d / 2; width: d; height: d; radius: d / 2; color: mk.c
            Text { anchors.centerIn: parent; text: mk.m?.n ?? ""; font.family: Theme.font; font.weight: Font.Bold; font.pixelSize: parent.d * 0.55; color: mk.c.hslLightness > 0.6 ? "#111111" : "#ffffff" }
        }
    }

    Image { id: still; anchors.fill: parent; source: Draw.picture; cache: false; asynchronous: false; smooth: true }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: win.saving ? 0 : 0.45; Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } } }
    // the chosen part, bright, with what's drawn on it. This is what gets saved
    Item {
        id: stage
        readonly property rect r: win.picked ? win.area : win.now?.kind === "area" ? win.span(win.now.points[0], win.now.points[win.now.points.length - 1]) : win.target ? win.inside(Qt.rect(win.target.x, win.target.y, win.target.w, win.target.h)) : Qt.rect(0, 0, 0, 0)
        x: r.x; y: r.y; width: r.width; height: r.height; clip: true
        Item {
            x: -stage.x; y: -stage.y; width: win.width; height: win.height
            Image { anchors.fill: parent; source: Draw.picture; cache: false; smooth: true }
            Repeater { model: win.marks; Mark { required property var modelData; m: modelData } }
            Mark { visible: win.now !== null && win.now.kind !== "area"; m: win.now }
        }
    }
    Rectangle { visible: stage.width > 0 && !win.saving; x: stage.x - 2; y: stage.y - 2; width: stage.width + 4; height: stage.height + 4; color: "transparent"; border.width: 2; border.color: Theme.accent; radius: win.picked ? 0 : Theme.r(6) }
    Rectangle {
        visible: win.now?.kind === "area"
        x: stage.x; y: stage.y > 34 ? stage.y - 32 : stage.y + 8; width: sz.implicitWidth + 20; height: 24; radius: Theme.r(12); color: Theme.bg
        Label { id: sz; anchors.centerIn: parent; text: Math.round(stage.width * still.sourceSize.width / win.width) + " × " + Math.round(stage.height * still.sourceSize.width / win.width); font.pixelSize: Theme.px(12) }
    }
    HoverHandler { id: hov; cursorShape: win.picked && win.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: !win.saving
        function at(e) { return [Math.max(0, Math.min(win.width, e.x)), Math.max(0, Math.min(win.height, e.y))] }
        onPressed: e => {
            if (e.button === Qt.RightButton) { if (win.picked || typing.visible) win.back(); else Draw.stop(); return }
            const p = at(e), out = p[0] < win.area.x || p[1] < win.area.y || p[0] > win.area.x + win.area.width || p[1] > win.area.y + win.area.height;
            if (typing.visible) { typing.keep(); return }
            if (!win.picked || (out && !win.marks.length)) { win.area = Qt.rect(0, 0, 0, 0); win.now = { kind: "area", points: [p, p] }; return }
            const m = { kind: win.tool, points: [p, p], colour: win.colours[win.colour], size: win.size };
            if (win.tool === "text") typing.open(p);
            else if (win.tool === "step") win.put(Object.assign(m, { points: [p], n: win.marks.filter(x => x.kind === "step").length + 1 }));
            else win.now = m;
        }
        onPositionChanged: e => {
            if (!win.now) return;
            let p = at(e); const n = win.now, a = n.points[0];
            if ((e.modifiers & Qt.ShiftModifier) && ["box", "round"].includes(n.kind)) { const d = Math.max(Math.abs(p[0] - a[0]), Math.abs(p[1] - a[1])); p = [a[0] + Math.sign(p[0] - a[0]) * d, a[1] + Math.sign(p[1] - a[1]) * d] }
            else if ((e.modifiers & Qt.ShiftModifier) && ["arrow", "marker"].includes(n.kind)) p = Math.abs(p[0] - a[0]) > Math.abs(p[1] - a[1]) ? [p[0], a[1]] : [a[0], p[1]];
            win.now = Object.assign({}, n, { points: n.kind === "pen" ? [...n.points, p] : [a, p] });
        }
        onReleased: {
            const n = win.now; win.now = null; if (!n) return;
            const r = win.span(n.points[0], n.points[n.points.length - 1]);
            if (n.kind === "area") { const t = Draw.wins.find(w => n.points[0][0] >= w.x && n.points[0][0] < w.x + w.w && n.points[0][1] >= w.y && n.points[0][1] < w.y + w.h);
                                     win.area = win.inside(r.width > 5 && r.height > 5 ? r : t ? Qt.rect(t.x, t.y, t.w, t.h) : Qt.rect(0, 0, win.width, win.height)); return }
            if (n.kind === "pen" || r.width > 3 || r.height > 3) win.put(n);
        }
    }
    TextInput {
        id: typing
        visible: false
        color: win.colours[win.colour]; font.family: Theme.font; font.weight: Font.Bold; font.pixelSize: [18, 26, 40][win.size]
        function open(p) { text = ""; x = p[0]; y = p[1] - font.pixelSize * 0.6; visible = true; forceActiveFocus() }
        function close() { visible = false; keys.forceActiveFocus() }
        function keep() { if (visible && text.trim()) win.put({ kind: "text", points: [[x, y]], colour: win.colours[win.colour], size: win.size, text: text }); close() }
        onAccepted: keep()
        Keys.onEscapePressed: close()
        Rectangle { anchors { fill: parent; margins: -6 } z: -1; color: Theme.alpha(Theme.bg, 0.35); radius: 8; border.width: 1; border.color: Theme.accent; width: Math.max(40, parent.width) }
    }
    Item {
        id: keys
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier, t = win.tools.find(t => t.key.charCodeAt(0) === e.key);
            if (e.key === Qt.Key_Escape) Draw.stop();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || (ctrl && e.key === Qt.Key_S)) win.finish(true);
            else if (ctrl && e.key === Qt.Key_C) win.finish(false);
            else if (ctrl && e.key === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) win.again(); else win.back() }
            else if (ctrl && e.key === Qt.Key_Y) win.again();
            else if (ctrl && e.key === Qt.Key_A) win.area = Qt.rect(0, 0, win.width, win.height);
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) win.colour = e.key - Qt.Key_1;
            else if (e.key === Qt.Key_BracketLeft) win.size = Math.max(0, win.size - 1);
            else if (e.key === Qt.Key_BracketRight) win.size = Math.min(2, win.size + 1);
            else if (t && !ctrl) win.tool = t.id;
            else return;
            e.accepted = true;
        }
    }
    Rectangle {
        visible: !win.picked && win.now === null && !win.saving
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        width: tip.implicitWidth + 36; height: 40; radius: Theme.r(20); color: Theme.bg; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
        Label { id: tip; anchors.centerIn: parent; text: "Drag over a part, or click a window. Enter takes the whole screen" }
    }
    // the tools, under the chosen part or in it when there's no room
    Rectangle {
        id: bar
        visible: win.picked && !win.saving
        width: row.implicitWidth + 20; height: 50; radius: Theme.r(25); color: Theme.bg; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
        x: Math.max(10, Math.min(win.width - width - 10, win.area.x + win.area.width / 2 - width / 2))
        y: win.area.y + win.area.height + 62 < win.height ? win.area.y + win.area.height + 12 : win.area.y > 70 ? win.area.y - 62 : win.height - 70
        MouseArea { anchors.fill: parent }
        HoverHandler { cursorShape: Qt.ArrowCursor }
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 3
            Repeater { model: win.tools; IconButton { required property var modelData; implicitWidth: 36; implicitHeight: 36; icon: modelData.icon; active: win.tool === modelData.id; onClicked: { typing.keep(); win.tool = modelData.id } } }
            Rectangle { implicitWidth: 1; implicitHeight: 24; color: Theme.alpha(Theme.text, 0.15); Layout.leftMargin: 6; Layout.rightMargin: 6 }
            Repeater {
                model: win.colours
                Rectangle {
                    required property string modelData
                    required property int index
                    implicitWidth: 24; implicitHeight: 24; radius: 12; color: modelData; border.width: 1; border.color: Theme.alpha(Theme.text, 0.3); Layout.leftMargin: 2; Layout.rightMargin: 2
                    Rectangle { visible: win.colour === parent.index; anchors { fill: parent; margins: -4 } radius: 16; color: "transparent"; border.width: 2; border.color: Theme.accent }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.colour = parent.index }
                }
            }
            IconButton { icon: "line_weight"; implicitWidth: 36; implicitHeight: 36; Layout.leftMargin: 4; onClicked: win.size = (win.size + 1) % 3; iconSize: [15, 19, 24][win.size] }
            Rectangle { implicitWidth: 1; implicitHeight: 24; color: Theme.alpha(Theme.text, 0.15); Layout.leftMargin: 6; Layout.rightMargin: 6 }
            IconButton { icon: "undo"; implicitWidth: 36; implicitHeight: 36; onClicked: win.back() }
            IconButton { visible: Extras.on("shotframe"); icon: "filter_frames"; active: Draw.framed; implicitWidth: 36; implicitHeight: 36; onClicked: Draw.framed = !Draw.framed }
            IconButton { icon: "content_copy"; implicitWidth: 36; implicitHeight: 36; onClicked: win.finish(false) }
            PillButton { text: "Save"; primary: true; Layout.leftMargin: 4; onClicked: win.finish(true) }
        }
    }
}
