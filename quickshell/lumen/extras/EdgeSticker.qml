import QtQuick
import QtQuick.Effects
import ".."

// Stickers: a white rim all around and a small shadow
Item {
    id: e
    property var d
    readonly property string kind: d?.kind ?? ""
    readonly property bool on: d?.on ?? false
    readonly property bool sits: ["button", "tile", "card", "note", "round"].includes(kind)
    readonly property int rim: kind === "card" ? 6 : kind === "note" ? 4 : 3
    readonly property real round: Math.min(parent?.parent?.radius ?? 16, height / 2)
    readonly property color fill: kind === "button" || kind === "tile" ? (on ? d.tone : "#fff3c2") : d?.fill ?? "transparent"
    RectangularShadow { visible: e.sits && !(e.d?.down ?? false); anchors { fill: parent; margins: -e.rim } radius: e.round + e.rim; offset: Qt.vector2d(0, e.kind === "card" ? 4 : 2); blur: e.kind === "card" ? 12 : 5; color: Qt.rgba(0.1, 0.07, 0, e.kind === "card" ? 0.4 : 0.32) }
    Rectangle { visible: e.sits; anchors { fill: parent; margins: -e.rim } radius: e.round + e.rim; color: e.fill; border.width: e.rim; border.color: "#ffffff" }
    Rectangle { visible: e.kind === "slider"; anchors { fill: parent; margins: -2 } radius: e.round + 2; color: "transparent"; border.width: 3; border.color: "#ffffff" }
    Rectangle { visible: e.kind === "switch"; anchors { fill: parent; margins: -2 } radius: 14; color: "transparent"; border.width: 2; border.color: Theme.text }
}
