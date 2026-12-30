import QtQuick
import ".."

// Newspaper: no boxes, only rules. A thick one over a story and a thin one under it
Item {
    id: e
    property var d
    readonly property string kind: d?.kind ?? ""
    readonly property bool on: d?.on ?? false
    readonly property color ink: Theme.text
    // a clipping on the desktop is cut out of the paper
    Rectangle { visible: e.kind === "card"; z: -1; anchors { fill: parent; margins: -7 } color: Theme.bg; border.width: 1; border.color: Theme.alpha(e.ink, 0.25) }
    Rectangle { visible: e.kind === "card" || e.kind === "note"; width: parent.width; height: 3; color: e.ink }
    Rectangle { visible: e.kind === "card"; y: 5; width: parent.width; height: 1; color: e.ink }
    Rectangle { visible: ["note", "row", "card"].includes(e.kind); anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(e.ink, e.kind === "row" ? 0.35 : 0.9) }
    Rectangle { visible: e.kind === "button" && !e.on || e.kind === "tile" && !e.on; anchors.fill: parent; color: "transparent"; border.width: 1; border.color: e.ink }
    Rectangle { visible: e.kind === "tile" && !e.on; anchors { fill: parent; margins: 2 } color: "transparent"; border.width: 1; border.color: Theme.alpha(e.ink, 0.35) }
    Rectangle { visible: e.kind === "slider"; anchors.fill: parent; color: "transparent"; border.width: 1; border.color: e.ink }
    // a box to tick on a form
    Rectangle {
        visible: e.kind === "switch"; anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter } width: 20; height: 20; color: "transparent"; border.width: 1.5; border.color: e.ink
        Repeater { model: e.on ? 2 : 0; Rectangle { required property int index; anchors.centerIn: parent; width: 21; height: 2.6; rotation: index ? 45 : -45; color: e.ink; antialiasing: true } }
    }
}
