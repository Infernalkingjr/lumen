import QtQuick

// One line of the widgets' right-click menu.
Rectangle {
    id: it
    property string icon
    property string text
    signal picked()
    width: parent?.width ?? 0; height: 32; radius: Theme.r(10)
    color: hover.hovered ? Theme.alpha(Theme.text, 0.08) : "transparent"
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: it.picked() }
    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: it.icon; size: 17; color: it.icon === "check" ? Theme.accent : Theme.subtext }
    Label { x: 38; anchors.verticalCenter: parent.verticalCenter; text: it.text }
}
