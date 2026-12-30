import QtQuick

// Round icon button with a hover tint.
Rectangle {
    id: b
    property alias icon: ic.name
    property alias iconSize: ic.size
    property alias filled: ic.filled
    property bool active: false
    property color iconColor: active ? Theme.accentFg : Theme.text
    signal clicked()
    signal rightClicked()
    signal scrolled(int delta)

    implicitWidth: 32
    implicitHeight: 32
    radius: Theme.r(height / 2)
    color: active && Theme.hollow === "all" ? "transparent" : active ? Theme.accent : (ma.containsMouse ? Theme.alpha(Theme.text, 0.1) : "transparent")
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    scale: ma.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }

    Dress { kind: "round"; active: Theme.style !== "" && b.active; fill: b.color; down: ma.pressed; on: true }
    Icon { id: ic; anchors.centerIn: parent; color: b.iconColor; size: 19 }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => e.button === Qt.RightButton ? b.rightClicked() : b.clicked()
        onWheel: e => b.scrolled(e.angleDelta.y)
    }
}
