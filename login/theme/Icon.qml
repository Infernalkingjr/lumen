import QtQuick
import QtQuick.Shapes

// Line icons drawn as paths, so no icon font is needed. Shapes from Lucide (ISC, see LICENSE.lucide).
Item {
    id: icon
    property string name
    property color color: "white"
    property real size: 20
    readonly property var paths: ({
        moon: "M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z",
        restart: "M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8M21 3v5h-5",
        power: "M12 2v10M18.4 6.6a9 9 0 1 1-12.77.04",
        arrow: "M5 12h14M12 5l7 7-7 7",
        down: "M6 9l6 6 6-6",
        check: "M20 6 9 17l-5-5",
        caps: "M9 17v-5H5l7-7 7 7h-4v5zM9 21h6",
        window: "M5 4h14a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM3 9h18",
        keyboard: "M4 5h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM6.5 9.5h.01M10 9.5h.01M14 9.5h.01M17.5 9.5h.01M8 15h8"
    })
    implicitWidth: size
    implicitHeight: size
    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.paths[icon.name] ?? "" }
        }
    }
}
