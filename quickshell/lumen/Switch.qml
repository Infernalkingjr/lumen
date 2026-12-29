import QtQuick

Rectangle {
    id: s
    property bool on: false
    signal toggled()
    implicitWidth: 42; implicitHeight: 24; radius: Theme.r(12)
    color: on ? Theme.accent : Theme.alpha(Theme.text, 0.16)
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    Rectangle {
        width: 18; height: 18; radius: Theme.r(9); y: 3; x: s.on ? 21 : 3
        color: s.on ? Theme.accentFg : Theme.subtext
        Behavior on x { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
    }
    Loader { anchors.fill: parent; active: Theme.win98; source: active ? "extras/Bevel.qml" : ""; onLoaded: item.down = true }
    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: s.toggled() }
}
