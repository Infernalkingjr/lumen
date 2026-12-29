import QtQuick
import QtQuick.Shapes
import Quickshell.Hyprland

// Workspaces as pellets, and a small round fellow that eats his way to the one you're on. Big pellets have windows, a ghost wants something.
Item {
    id: root
    property var all: []
    property int now: 1
    property int count: 5
    readonly property int step: 18
    implicitWidth: count * step; implicitHeight: 28
    property int was: now
    onNowChanged: { pac.west = now < was; was = now; chew.restart() }
    Repeater {
        model: root.count
        Item {
            id: spot
            required property int index
            readonly property var ws: root.all.find(w => w.id === index + 1)
            readonly property bool busy: ws !== undefined && (ws.toplevels?.values?.length ?? 1) > 0
            x: index * root.step; width: root.step; height: root.height
            readonly property bool eaten: Math.abs(pac.x + pac.width / 2 - x - width / 2) < 8
            Rectangle { visible: !ghost.visible; anchors.centerIn: parent; width: spot.busy ? 8 : 4; height: width; radius: width / 2; color: spot.busy ? Theme.text : Theme.alpha(Theme.text, 0.4); opacity: spot.eaten ? 0 : 1 }
            Item {
                id: ghost
                visible: (spot.ws?.urgent ?? false) && !spot.eaten; anchors.centerIn: parent; width: 13; height: 14
                Rectangle { width: 13; height: 13; radius: 6.5; color: Theme.red } Rectangle { y: 6; width: 13; height: 6; color: Theme.red }
                Repeater { model: 3; Rectangle { required property int index; x: index * 4.5; y: 10; width: 4; height: 4; radius: 2; color: Theme.red } }
                Repeater { model: 2; Rectangle { required property int index; x: 2.5 + index * 5; y: 4; width: 3; height: 4; radius: 1.5; color: "white" } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + (spot.index + 1) + " })") }
        }
    }
    Item {
        id: pac
        property bool west: false
        property real mouth: 34
        visible: root.now > 0
        width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
        x: (Math.max(1, root.now) - 1) * root.step + 1
        Behavior on x { NumberAnimation { id: walk; duration: Theme.ms(420); easing.type: Easing.InOutQuad } }
        rotation: west ? 180 : 0
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: Theme.yellow; strokeWidth: -1; startX: 8; startY: 8; PathAngleArc { centerX: 8; centerY: 8; radiusX: 8; radiusY: 8; startAngle: pac.mouth; sweepAngle: 360 - 2 * pac.mouth; moveToStart: false } PathLine { x: 8; y: 8 } }
        }
        // only chews while he walks
        SequentialAnimation { id: chew; loops: Theme.ms(1) ? 3 : 0; NumberAnimation { target: pac; property: "mouth"; to: 4; duration: 75 } NumberAnimation { target: pac; property: "mouth"; to: 38; duration: 75 } }
    }
}
