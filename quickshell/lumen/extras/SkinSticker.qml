import QtQuick
import QtQuick.Effects
import ".."

// The island is one big sticker: a white rim, a shadow under it, and light on the plastic
SkinBox {
    id: s
    readonly property real r: island.radius
    RectangularShadow {
        parent: s.win.contentItem; z: -1; visible: s.visible; x: s.island.x - 4; y: s.island.y - 4; width: s.island.width + 8; height: s.island.height + 8
         radius: s.r + 4; offset: Qt.vector2d(0, 4); blur: 12; color: Qt.rgba(0.1, 0.07, 0, 0.42) }
    Rectangle { anchors { fill: parent; margins: -4 } radius: s.r + 4; color: "transparent"; border.width: 4.5; border.color: "#ffffff" }
    // light on the plastic
    Rectangle { x: s.r * 0.7; y: 3; width: Math.min(46, parent.width * 0.2); height: 3; radius: 2; color: "#ffffff"; opacity: 0.75 }
}
