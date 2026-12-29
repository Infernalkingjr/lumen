import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Drag between two points: how far, how wide, how high, in the screen's own pixels
Scope {
    id: root
    property var screen: null
    Connections { target: Extras; function onAct(id, what) { if (id === "measure") root.screen = root.screen ? null : Lumen.focusedScreen() } }
    LazyLoader {
        active: root.screen !== null
        PanelWindow {
            id: win
            screen: root.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "#26000000"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-measure"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            readonly property real k: screen?.devicePixelRatio || 1
            property point a
            property point b
            property bool any: false
            readonly property int w: Math.round(Math.abs(b.x - a.x) * k)
            readonly property int h: Math.round(Math.abs(b.y - a.y) * k)
            readonly property real left: Math.min(a.x, b.x)
            readonly property real top: Math.min(a.y, b.y)
            HoverHandler { id: hov; cursorShape: Qt.CrossCursor }
            // a line through the pointer, both ways, to line things up
            Rectangle { visible: !ma.pressed; x: hov.point.position.x; width: 1; height: parent.height; color: Theme.alpha(Theme.accent, 0.6) }
            Rectangle { visible: !ma.pressed; y: hov.point.position.y; height: 1; width: parent.width; color: Theme.alpha(Theme.accent, 0.6) }
            Rectangle { visible: win.any; x: win.left; y: win.top; width: Math.abs(win.b.x - win.a.x); height: Math.abs(win.b.y - win.a.y); color: Theme.alpha(Theme.accent, 0.14); border.width: 1; border.color: Theme.accent }
            Rectangle {      // straight from one to the other
                visible: win.any && win.w > 2 && win.h > 2
                x: win.a.x; y: win.a.y; width: Math.hypot(win.b.x - win.a.x, win.b.y - win.a.y); height: 1; color: Theme.text; antialiasing: true; transformOrigin: Item.TopLeft; rotation: Math.atan2(win.b.y - win.a.y, win.b.x - win.a.x) * 180 / Math.PI
            }
            component Tag: Rectangle { property alias text: tl.text; width: tl.implicitWidth + 18; height: 26; radius: Theme.r(13); color: Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.15); Label { id: tl; anchors.centerIn: parent; font.weight: Font.DemiBold; font.features: { "tnum": 1 } } }
            Tag { visible: win.any; text: win.w + " × " + win.h + (win.w && win.h ? ",  " + Math.round(Math.hypot(win.w, win.h)) + " across" : "")
                  x: Math.max(8, Math.min(win.width - width - 8, win.left + Math.abs(win.b.x - win.a.x) / 2 - width / 2)); y: win.top + Math.abs(win.b.y - win.a.y) + 44 < win.height ? win.top + Math.abs(win.b.y - win.a.y) + 10 : Math.max(8, win.top - 36) }
            Tag { visible: !win.any; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 } text: "Drag between two points. Shift keeps it straight, Enter copies, Escape stops" }
            MouseArea {
                id: ma
                anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: e => { if (e.button === Qt.RightButton) { root.screen = null; return } win.a = Qt.point(Math.round(e.x), Math.round(e.y)); win.b = win.a; win.any = true }
                onPositionChanged: e => { let x = Math.round(e.x), y = Math.round(e.y); if (e.modifiers & Qt.ShiftModifier) { if (Math.abs(x - win.a.x) > Math.abs(y - win.a.y)) y = win.a.y; else x = win.a.x } win.b = Qt.point(x, y) }
            }
            Item {
                focus: true; Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: root.screen = null
                Keys.onReturnPressed: if (win.any) { Quickshell.execDetached(["wl-copy", "--", win.w + "x" + win.h]); Action.show("content_copy", win.w + " × " + win.h); root.screen = null }
            }
        }
    }
}
