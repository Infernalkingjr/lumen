import QtQuick
import ".."

// The corner of an open panel that changes its size
Item {
    id: g
    property var win
    readonly property bool busy: area.pressed
    width: 26; height: 26
    opacity: area.containsMouse || area.pressed ? 1 : 0.35
    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
    Repeater {
        model: 2
        Rectangle {
            required property int index
            width: 9 + index * 7; height: 2; radius: 1; color: Theme.text; rotation: g.win?.bottom ? 45 : -45
            x: 15 - index * 2.5 - width / 2; y: g.win?.bottom ? 10 + index * 2.5 : 15 - index * 2.5
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent; hoverEnabled: true; cursorShape: g.win?.bottom ? Qt.SizeBDiagCursor : Qt.SizeFDiagCursor; preventStealing: true
        property real y0: 0
        property real was: 1
        function at(e) { return mapToItem(null, e.x, e.y).y }
        onPressed: e => { y0 = at(e); was = g.win.grow }
        onPositionChanged: e => { if (!pressed) return; const h = Math.max(120, g.win.current.implicitHeight), d = (at(e) - y0) * (g.win.bottom ? -1 : 1); if (Math.abs(d) > 3 || PanelSizes.of(g.win.panel) !== was) PanelSizes.set(g.win.panel, was + d / h) }
        onDoubleClicked: PanelSizes.set(g.win.panel, 1)
    }
}
