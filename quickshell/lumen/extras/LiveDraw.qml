import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."

// Drawing on the screen while it goes on underneath, and a laser pointer. Drawing takes the mouse and keys until Escape;
// the laser takes nothing: Hyprland says where the pointer is, so everything can still be clicked.
Scope {
    id: root
    property var screen: null        // where it's drawn on
    property bool laser: false
    property var trail: []           // { x, y, at }
    Connections { target: Extras; function onAct(id, what) { if (id !== "livedraw") return; if (what === "laser") root.point(!root.laser); else { if (root.laser) root.point(false); root.screen = root.screen ? null : Lumen.focusedScreen() } } }
    readonly property string off: "if lumen_laser then pcall(function() lumen_laser:set_enabled(false) end) lumen_laser = nil end "
    function point(on) {
        laser = on; trail = []; Extras.dot("livedraw", on ? { icon: "flare", tone: "red", what: "laser" } : null);
        Quickshell.execDetached(["hyprctl", "eval", off + (on ? `local x, y = -1, -1 lumen_laser = hl.timer(function() local p = hl.get_cursor_pos() if p.x ~= x or p.y ~= y then x, y = p.x, p.y hl.dispatch(hl.dsp.event("lumen-laser " .. math.floor(x) .. " " .. math.floor(y))) end end, { timeout = 16, type = "repeat" })` : "")]);
    }
    Component.onDestruction: if (laser) point(false)
    Connections {
        target: Hyprland
        enabled: root.laser
        function onRawEvent(e) {
            if (e.name === "configreloaded") root.point(true);
            else if (e.name === "custom" && e.data.startsWith("lumen-laser ")) { const p = e.data.split(" "); root.trail = [...root.trail, { x: Number(p[1]), y: Number(p[2]), at: Date.now() }].slice(-24) }
        }
    }
    // the tail follows, and is gone when the pointer rests
    Timer { interval: 40; repeat: true; running: root.trail.length > 1; onTriggered: { const n = Date.now() - 260, l = root.trail.filter((p, i) => p.at > n || i === root.trail.length - 1); if (l.length !== root.trail.length) root.trail = l } }
    Variants {
        model: root.laser ? Quickshell.screens : []
        PanelWindow {
            id: lz
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"; mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-laser"
            readonly property var at: root.trail[root.trail.length - 1] ?? null
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; visible: root.trail.length > 1
                ShapePath { strokeColor: "#88ff3b30"; strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.trail.map(p => Qt.point(p.x - lz.modelData.x, p.y - lz.modelData.y)) } }
            }
            Rectangle { visible: lz.at !== null; x: (lz.at?.x ?? 0) - lz.modelData.x - 14; y: (lz.at?.y ?? 0) - lz.modelData.y - 14; width: 28; height: 28; radius: 14; color: "#40ff3b30"
                        Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: "#ff3b30"; border.width: 2; border.color: "#ffd0cc" } }
        }
    }
    LazyLoader {
        active: root.screen !== null
        PanelWindow {
            id: win
            screen: root.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-livedraw"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            property var lines: []           // { points, colour, size, kind }
            property var now: null
            property string tool: "pen"
            property int colour: 0
            property int size: 1
            readonly property var colours: ["#ff3b30", "#ffcc00", "#34c759", "#0a84ff", "#ffffff", "#000000"]
            readonly property var tools: [{ id: "pen", icon: "draw", key: "P" }, { id: "arrow", icon: "north_east", key: "A" }, { id: "box", icon: "rectangle", key: "B" }, { id: "round", icon: "circle", key: "O" }]
            function path(l) {
                const p = l.points, a = p[0], b = p[p.length - 1];
                if (l.kind === "pen") return p;
                if (l.kind === "box") return [a, Qt.point(b.x, a.y), b, Qt.point(a.x, b.y), a];
                if (l.kind === "round") return Array.from({ length: 65 }, (_, i) => Qt.point((a.x + b.x) / 2 + (b.x - a.x) / 2 * Math.cos(i * Math.PI / 32), (a.y + b.y) / 2 + (b.y - a.y) / 2 * Math.sin(i * Math.PI / 32)));
                const t = Math.atan2(b.y - a.y, b.x - a.x), h = 14 + l.size * 8, end = d => Qt.point(b.x - h * Math.cos(t + d), b.y - h * Math.sin(t + d));
                return [a, b, end(0.5), b, end(-0.5)];
            }
            component Line: Shape {
                property var l
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: l?.colour ?? "transparent"; strokeWidth: [3, 6, 12][l?.size ?? 1]; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathPolyline { path: l ? win.path(l) : [] } }
            }
            Repeater { model: ScriptModel { values: win.lines; objectProp: "id" } Line { required property var modelData; l: modelData } }
            Line { visible: win.now !== null; l: win.now }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.CrossCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: e => { if (e.button === Qt.RightButton) win.lines = win.lines.slice(0, -1); else win.now = { id: Date.now(), kind: win.tool, colour: win.colours[win.colour], size: win.size, points: [Qt.point(e.x, e.y), Qt.point(e.x, e.y)] } }
                onPositionChanged: e => { if (win.now) win.now = Object.assign({}, win.now, { points: win.now.kind === "pen" ? [...win.now.points, Qt.point(e.x, e.y)] : [win.now.points[0], Qt.point(e.x, e.y)] }) }
                onReleased: { if (win.now) win.lines = [...win.lines, win.now]; win.now = null }
            }
            Item {
                focus: true; Component.onCompleted: forceActiveFocus()
                Keys.onPressed: e => {
                    const t = win.tools.find(t => t.key.charCodeAt(0) === e.key), ctrl = e.modifiers & Qt.ControlModifier;
                    if (e.key === Qt.Key_Escape) root.screen = null;
                    else if (ctrl && e.key === Qt.Key_Z) win.lines = win.lines.slice(0, -1);
                    else if (e.key === Qt.Key_C || e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) win.lines = [];
                    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) win.colour = e.key - Qt.Key_1;
                    else if (t) win.tool = t.id; else return;
                    e.accepted = true;
                }
            }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
                width: row.implicitWidth + 20; height: 50; radius: Theme.r(25); color: Theme.bg; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12); opacity: win.now ? 0.25 : 1
                MouseArea { anchors.fill: parent }
                HoverHandler { cursorShape: Qt.ArrowCursor }
                RowLayout {
                    id: row
                    anchors.centerIn: parent; spacing: 3
                    Repeater { model: win.tools; IconButton { required property var modelData; implicitWidth: 36; implicitHeight: 36; icon: modelData.icon; active: win.tool === modelData.id; onClicked: win.tool = modelData.id } }
                    Repeater {
                        model: win.colours
                        Rectangle {
                            required property string modelData
                            required property int index
                            implicitWidth: 24; implicitHeight: 24; radius: 12; color: modelData; border.width: 1; border.color: Theme.alpha(Theme.text, 0.3); Layout.leftMargin: index ? 2 : 10; Layout.rightMargin: 2
                            Rectangle { visible: win.colour === parent.index; anchors { fill: parent; margins: -4 } radius: 16; color: "transparent"; border.width: 2; border.color: Theme.accent }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: win.colour = parent.index }
                        }
                    }
                    IconButton { icon: "line_weight"; implicitWidth: 36; implicitHeight: 36; Layout.leftMargin: 6; iconSize: [15, 19, 24][win.size]; onClicked: win.size = (win.size + 1) % 3 }
                    IconButton { icon: "undo"; implicitWidth: 36; implicitHeight: 36; onClicked: win.lines = win.lines.slice(0, -1) }
                    IconButton { icon: "delete"; implicitWidth: 36; implicitHeight: 36; onClicked: win.lines = [] }
                    PillButton { text: "Done"; primary: true; Layout.leftMargin: 4; onClicked: root.screen = null }
                }
            }
        }
    }
}
