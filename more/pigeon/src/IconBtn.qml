import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: btn
    property string icon: ""
    property string tip: ""
    property bool filled: false
    property bool on: false
    property real size: 34
    property color ink: on ? theme.accentForeground : win.ink
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    radius: height / 2
    color: on ? theme.accent : hover.hovered ? win.veil(.12) : "transparent"
    scale: tap.pressed ? .92 : 1
    Behavior on scale { NumberAnimation { duration: 120 } }
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Accessible.onPressAction: clicked()

    Icon { anchors.centerIn: parent; name: btn.icon; filled: btn.filled; color: btn.ink; size: btn.size * .57 }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: btn.clicked() }
    ToolTip {
        visible: hover.hovered && btn.tip !== ""
        delay: 500
        text: btn.tip
        y: parent.height + 4
        contentItem: Text { text: btn.tip; color: win.ink; font.pixelSize: 12 }
        background: Rectangle { color: win.raised; radius: 9 }
    }
}
