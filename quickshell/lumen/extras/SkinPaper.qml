import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import ".."
import "styles.js" as Styles

// Three sheets, one over the other, each cut with scissors: the lower edge is never quite straight
SkinBox {
    id: s
    readonly property bool below: true
    component Sheet: Item {
        id: sh
        property real more: 0        // how far it looks out from under the one on top
        property color ink
        property int seed: 1
        x: -more * 0.9; width: parent.width + more * 1.8; height: parent.height + more + 5
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#2a1a08"; shadowOpacity: 0.42; shadowBlur: 0.5; blurMax: 16; shadowVerticalOffset: 3; shadowHorizontalOffset: 1 }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: sh.ink; PathSvg { path: Styles.cut(Math.round(sh.width), Math.round(sh.height) - 5, 0, sh.seed, 2.6) } }
        }
    }
    transform: Scale { origin.y: s.win.height / 2; yScale: 1 }
    Item {
        anchors.fill: parent; transform: Scale { origin.y: s.height; yScale: 1 }
        rotation: s.win.bottom ? 180 : 0
        Sheet { more: 13; ink: Theme.accent2; seed: 3 }
        Sheet { more: 6; ink: Theme.accent; seed: 8 }
        Sheet { more: 0; ink: Theme.ground; seed: 5 }
    }
}
