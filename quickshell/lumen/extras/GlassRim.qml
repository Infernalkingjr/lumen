import QtQuick
import QtQuick.Shapes
import ".."

// Light on the island's glass: a soft shine from above, a bright line where the edge catches it, and a dark one just inside
Item {
    id: g
    property var win
    property Item island
    readonly property real l: island.x
    readonly property real r: island.x + island.width
    readonly property real h: win.attached ? island.bodyHeight : island.height
    readonly property real f: win.flare
    readonly property real cr: Math.max(0.1, Math.min(island.radius, h - f, island.width / 2))
    readonly property color light: Theme.dark ? "#ffffff" : "#ffffff"
    component Edge: Shape {
        id: e
        property real inset: 0
        property color line: "transparent"
        property bool shine: false
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; visible: g.win.attached
        transform: Scale { origin.y: g.win.height / 2; yScale: g.win.bottom ? -1 : 1 }
        ShapePath {
            strokeWidth: e.shine ? -1 : 1; strokeColor: e.line; fillColor: e.shine ? "white" : "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin
            fillGradient: e.shine ? sheen : null
            startX: g.l - g.f + e.inset; startY: 0
            PathArc { x: g.l + e.inset; y: g.f; radiusX: Math.max(0.1, g.f); radiusY: Math.max(0.1, g.f) }
            PathLine { x: g.l + e.inset; y: g.h - g.cr }
            PathArc { x: g.l + g.cr; y: g.h - e.inset; radiusX: g.cr - e.inset; radiusY: g.cr - e.inset; direction: PathArc.Counterclockwise }
            PathLine { x: g.r - g.cr; y: g.h - e.inset }
            PathArc { x: g.r - e.inset; y: g.h - g.cr; radiusX: g.cr - e.inset; radiusY: g.cr - e.inset; direction: PathArc.Counterclockwise }
            PathLine { x: g.r - e.inset; y: g.f }
            PathArc { x: g.r + g.f - e.inset; y: 0; radiusX: Math.max(0.1, g.f); radiusY: Math.max(0.1, g.f) }
        }
    }
    LinearGradient { id: sheen; x1: 0; y1: 0; x2: 0; y2: g.h; GradientStop { position: 0; color: Theme.alpha(g.light, 0.13) } GradientStop { position: Math.min(0.5, 26 / g.h); color: Theme.alpha(g.light, 0.02) } GradientStop { position: Math.max(0.51, 1 - 14 / g.h); color: Theme.alpha(g.light, 0) } GradientStop { position: 1; color: Theme.alpha(g.light, 0.14) } }
    Edge { shine: true }
    Edge { inset: 1.5; line: Qt.rgba(0, 0, 0, 0.22) }
    Edge { inset: 0.5; line: Theme.alpha(g.light, Theme.dark ? 0.42 : 0.9) }
    // floating
    Rectangle {
        visible: !g.win.attached; x: g.island.x; y: g.island.y; width: g.island.width; height: g.island.height; radius: g.island.radius; color: "transparent"; border.width: 1; border.color: Theme.alpha(g.light, Theme.dark ? 0.42 : 0.9)
        gradient: Gradient { GradientStop { position: 0; color: Theme.alpha(g.light, 0.2) } GradientStop { position: Math.min(0.5, 24 / g.h); color: Theme.alpha(g.light, 0.03) } GradientStop { position: Math.max(0.51, 1 - 12 / g.h); color: Theme.alpha(g.light, 0) } GradientStop { position: 1; color: Theme.alpha(g.light, 0.12) } }
        Rectangle { anchors { fill: parent; margins: 1 } radius: parent.radius - 1; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.2) }
    }
}
