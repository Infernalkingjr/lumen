import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import ".."
import "../ActionRules.js" as Actions
import "ToolRules.js" as Rules

// Hold the key, draw a letter with the mouse, let go: each letter does what you picked
Scope {
    id: root
    property bool open: false
    property var points: []
    property string said: ""         // the letter, for a moment
    HotKey { extra: "letters"; name: "Draw a letter"; onDown: { hide.stop(); root.points = []; root.said = ""; root.open = true } onUp: root.done() }
    function done() {
        if (!open || said) return;
        const l = Rules.letter(points), what = l ? Extras.opt("letters", l.toLowerCase()) : "";
        said = l || "?"; if (points.length < 6) { open = false; return }
        hide.what = what; hide.interval = Math.max(1, Theme.ms(what ? 260 : 600)); hide.restart();
    }
    function name(v) { const p = Actions.part(v), a = Actions.LIST.find(x => x.id === p.id); return p.id === "app" ? Action.app(p.arg)?.name ?? "No app" : p.id === "scene" || p.id === "run" ? p.arg || a.name : v ? a?.name ?? "" : "Does nothing yet" }
    Timer { id: hide; property string what; onTriggered: { root.open = false; if (what) go.restart() } }
    Timer { id: go; interval: 120; onTriggered: Action.act(hide.what) }      // the keyboard is back with the window by then
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "#26000000"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-letters"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            MouseArea {
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.CrossCursor; focus: true
                Keys.onEscapePressed: root.open = false
                onPositionChanged: e => { if (root.said) return; const l = root.points[root.points.length - 1]; if (!l || Math.hypot(e.x - l[0], e.y - l[1]) > 3) root.points = [...root.points, [e.x, e.y]].slice(-1500) }
                onClicked: root.done()
            }
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: root.said === "?" ? Theme.yellow : Theme.accent; strokeWidth: 9; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: root.points.map(p => Qt.point(p[0], p[1])) } }
            }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 60 }
                width: tip.implicitWidth + 40; height: 46; radius: Theme.r(23); color: Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
                Label { id: tip; anchors.centerIn: parent; font.weight: Font.DemiBold; text: root.said === "?" ? "That isn't a letter I know" : root.said ? root.said + ":  " + root.name(Extras.opt("letters", root.said.toLowerCase())) : "Draw  " + ["C", "L", "M", "N", "O", "S", "V", "W", "Z"].filter(l => Extras.opt("letters", l.toLowerCase())).join("  ") }
            }
        }
    }
}
