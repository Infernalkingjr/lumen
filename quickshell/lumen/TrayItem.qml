import QtQuick
import Quickshell
import Quickshell.Widgets

// One system tray icon. Left click = open the app, right click = its menu.
MouseArea {
    id: root
    property var item
    implicitWidth: 28
    implicitHeight: 28
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

    Rectangle {
        anchors.fill: parent; radius: Theme.r(height / 2)
        color: root.containsMouse ? Theme.alpha(Theme.text, 0.1) : "transparent"
    }
    IconImage {
        anchors.centerIn: parent
        implicitSize: 17
        source: root.item?.icon ?? ""
    }
    onClicked: e => {
        if (!item) return;
        if (e.button === Qt.RightButton || item.onlyMenu) {
            if (item.hasMenu) menu.open();
        } else if (e.button === Qt.MiddleButton) {
            item.secondaryActivate();
        } else {
            item.activate();
        }
    }
    onWheel: e => item?.scroll(e.angleDelta.y, false)
    QsMenuAnchor {
        id: menu
        menu: root.item?.menu ?? null
        anchor.item: root
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
    }
}
