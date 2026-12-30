import QtQuick
import QtQuick.Effects
import ".."

// Paper: every button is a piece of its own, lying a little above what's under it. Pressed, it lies flat. A switch is a slot that's cut out
Item {
    id: e
    property var d
    readonly property string kind: d?.kind ?? ""
    readonly property bool flat: kind === "slider" || kind === "switch" || (d?.down ?? false)
    readonly property bool card: kind === "card"
    readonly property color fill: kind === "button" || kind === "tile" || kind === "note" ? (d?.on ? d.tone : Theme.surface) : d?.fill ?? "transparent"
    RectangularShadow { visible: !e.flat; anchors.fill: parent; radius: Theme.r(18); offset: Qt.vector2d(e.card ? 2 : 0.5, e.card ? 5 : 2); blur: e.card ? 14 : 5; color: Qt.rgba(0.2, 0.13, 0.05, e.card ? 0.42 : 0.34) }
    Rectangle { visible: !e.flat || e.kind === "button" || e.kind === "tile"; anchors.fill: parent; radius: Theme.r(18); color: e.fill; clip: true
                Image { anchors.fill: parent; source: "paper.png"; fillMode: Image.Tile; opacity: 0.55 } }
    // light on the upper edge, where the scissors went through
    Rectangle { visible: !e.flat; x: 1; width: parent.width - 2; height: 1; color: "#ffffff"; opacity: 0.55 }
    // the edge of a slot throws its shadow into it
    Rectangle { visible: e.kind === "slider" || e.kind === "switch"; width: parent.width; height: 5; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.2, 0.13, 0.05, 0.38) } GradientStop { position: 1; color: "transparent" } } }
    Rectangle { visible: e.kind === "slider" || e.kind === "switch"; width: 3; height: parent.height; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(0.2, 0.13, 0.05, 0.22) } GradientStop { position: 1; color: "transparent" } } }
}
