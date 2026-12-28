import QtQuick
import QtQuick.Shapes

// A concave corner: fills the gap between the top edge and the island's side with a smooth curve.
Shape {
    id: f
    property real size: 14
    property color color: "black"
    property bool mirrored: false
    property bool flipped: false     // for the bottom edge
    width: size; height: size
    preferredRendererType: Shape.CurveRenderer
    transform: Scale { origin.x: f.size / 2; origin.y: f.size / 2; xScale: f.mirrored ? -1 : 1; yScale: f.flipped ? -1 : 1 }

    ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillColor: f.color
        startX: 0; startY: 0
        // reach 2px under the island, so no seam shows where they meet
        PathLine { x: f.size + 2; y: 0 }
        PathLine { x: f.size + 2; y: f.size }
        PathLine { x: f.size; y: f.size }
        PathArc { x: 0; y: 0; radiusX: f.size; radiusY: f.size; direction: PathArc.Counterclockwise }
    }
}
