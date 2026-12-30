import QtQuick
import QtQuick.Shapes
import ".."
import "styles.js" as Styles

// The island with a line around it by hand. On paper there's a grid, like in a maths book, and on the board some chalk that wasn't wiped off
SkinBox {
    id: s
    readonly property real w: Math.round(island.width)
    readonly property real h: Math.round(island.bodyHeight)
    Item {
        anchors.fill: parent; clip: true
        Repeater { model: Theme.dark ? 0 : Math.ceil(s.h / 18); Rectangle { required property int index; y: index * 18 + 9; width: s.w; height: 1; color: "#2458b8"; opacity: 0.09 } }
        Repeater { model: Theme.dark ? 0 : Math.ceil(s.w / 18); Rectangle { required property int index; x: index * 18 + 9; width: 1; height: s.h; color: "#2458b8"; opacity: 0.09 } }
        Shape { visible: Theme.dark; anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Theme.alpha(Theme.text, 0.02); strokeWidth: 30; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: "M-20 " + s.h * 0.3 + "Q" + s.w * 0.4 + " " + s.h * 0.05 + " " + s.w * 0.7 + " " + s.h * 0.34 + "T" + (s.w + 30) + " " + s.h * 0.2 + "M20 " + s.h * 0.8 + "Q" + s.w * 0.5 + " " + s.h * 0.55 + " " + s.w * 0.9 + " " + s.h * 0.86 } } }
    }
    Shape {
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Theme.text; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: Styles.box(s.w - 6, s.h - 6, 4, 1.7, 5) } }
        transform: Translate { x: 3; y: 3 }
    }
}
