import QtQuick
import QtQuick.Shapes
import ".."
import "IslandRules.js" as Rules

Row {
    id: m
    property var piece
    readonly property bool shown: true
    readonly property real phase: Rules.moon(piece.now.getTime())
    spacing: 6
    Item {
        width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
        Rectangle { anchors.fill: parent; radius: 8; color: Theme.alpha(Theme.text, 0.2) }
        // the lit part: half a circle, and half an ellipse that's as wide as the phase makes it
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: 8; xScale: m.phase < 0.5 ? 1 : -1 }     // it grows from the right, and goes that way too
            ShapePath {
                strokeWidth: -1; fillColor: Theme.text; startX: 8; startY: 0
                PathArc { x: 8; y: 16; radiusX: 8; radiusY: 8 }
                PathArc { x: 8; y: 0; radiusX: Math.max(0.01, 8 * Math.abs(Math.cos(2 * Math.PI * m.phase))); radiusY: 8; direction: Math.cos(2 * Math.PI * m.phase) > 0 ? PathArc.Counterclockwise : PathArc.Clockwise }
            }
        }
    }
    Label { visible: Extras.opt("moon", "name"); anchors.verticalCenter: parent.verticalCenter; text: Rules.moonName(m.phase); font.family: Theme.bar; font.pixelSize: Theme.barPx(12) }
}
