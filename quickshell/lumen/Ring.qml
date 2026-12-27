import QtQuick
import QtQuick.Shapes

// A round gauge, 0 to 1.
Item {
    id: r
    property real value: 0
    property real size: 20
    property real line: 3
    property color color: Theme.accent
    implicitWidth: size; implicitHeight: size
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: r.line; strokeColor: Theme.alpha(Theme.text, 0.14); fillColor: "transparent"
            PathAngleArc { centerX: r.size / 2; centerY: r.size / 2; radiusX: (r.size - r.line) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: r.value > 0 ? r.line : -1; strokeColor: r.color; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: r.size / 2; centerY: r.size / 2; radiusX: (r.size - r.line) / 2; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0, Math.min(1, r.value)) }
        }
    }
}
