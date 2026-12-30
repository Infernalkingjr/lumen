import QtQuick

Rectangle {
    id: s
    property bool on: false
    signal toggled()
    implicitWidth: 42; implicitHeight: 24; radius: Theme.r(12)
    color: Theme.hollow ? "transparent" : on ? Theme.accent : Theme.alpha(Theme.text, 0.16)
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    Dress { kind: "switch"; fill: s.color; on: s.on }
    Rectangle {
        visible: !Theme.hollow
        width: Motion.on && press.pressed ? 22 : 18; height: 18; radius: Theme.r(9); y: 3; x: s.on ? 39 - width : 3
        color: s.on ? Theme.accentFg : Theme.subtext
        Behavior on width { enabled: Motion.on; NumberAnimation { duration: Motion.quick; easing.type: Easing.OutQuint } }
        Behavior on x { NumberAnimation { duration: Motion.on ? Motion.pop : Theme.ms(160); easing.type: Motion.on ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.2 } }
    }
    MouseArea { id: press; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: s.toggled() }
}
