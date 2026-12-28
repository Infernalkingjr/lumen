import QtQuick
import Quickshell

Rectangle {
    id: a
    property real size: 148
    property color ink: Theme.accent
    property color face: Theme.alpha(ink, 0.16)
    implicitWidth: size; implicitHeight: size; radius: size / 2; color: face
    readonly property real hours: clock.date.getHours() % 12 + clock.date.getMinutes() / 60
    Repeater {
        model: 60
        Item {
            required property int index
            anchors.fill: parent; rotation: index * 6
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 1.5; height: parent.index % 5 ? 3 : 5; radius: 1; color: Theme.alpha(a.ink, parent.index % 5 ? 0.35 : 0.8) }
        }
    }
    Repeater {
        model: 12
        Label {
            required property int index
            readonly property real t: (index + 1) * Math.PI / 6
            readonly property real r: a.size * 0.375
            x: a.size / 2 + Math.sin(t) * r - width / 2; y: a.size / 2 - Math.cos(t) * r - height / 2
            text: index + 1; font.pixelSize: a.size * 0.105; font.weight: Font.DemiBold; color: a.ink
        }
    }
    component Hand: Item {
        property real len; property real thick: 5
        anchors.fill: parent
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: a.size / 2 - parent.len; width: parent.thick; height: parent.len - 4; radius: Theme.r(width / 2); color: a.ink; antialiasing: true }
    }
    Hand { len: a.size * 0.27; rotation: a.hours * 30 }
    Hand { len: a.size * 0.42; thick: 3.5; rotation: clock.date.getMinutes() * 6 }
    Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 5; color: "transparent"; border.width: 2; border.color: a.ink }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
