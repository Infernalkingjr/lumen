import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// The files on the island. Drag one out, or all of them by the handle at the end.
ColumnLayout {
    id: root
    property bool dragging: false
    spacing: 6
    component Grip: MouseArea {
        id: grip
        property var urls: []
        property Item face
        hoverEnabled: true; cursorShape: Qt.OpenHandCursor; preventStealing: true
        property point from
        onPressed: e => from = Qt.point(e.x, e.y)
        onPositionChanged: e => {
            if (!pressed || root.dragging || Math.abs(e.x - from.x) + Math.abs(e.y - from.y) < 8) return;
            root.dragging = true;
            face.grabToImage(r => { ghost.Drag.imageSource = r.url; ghost.Drag.mimeData = { "text/uri-list": Array.from(grip.urls) }; ghost.Drag.active = true });
        }
    }
    RowLayout {
        spacing: 6
        Item {
            id: ghost
            Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction; Drag.proposedAction: Qt.CopyAction; Drag.hotSpot: Qt.point(24, 24)
            // they stay on the island: whether they were taken isn't something every app says
            Drag.onDragFinished: { Drag.active = false; root.dragging = false }
        }
        ListView {
            Layout.fillWidth: true; implicitHeight: 74
            orientation: ListView.Horizontal; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds; interactive: contentWidth > width && !root.dragging
            model: Shelf.files
            delegate: Item {
                id: f
                required property string modelData
                width: 70; height: 74
                Rectangle { anchors.fill: parent; radius: Theme.r(12); color: Theme.alpha(Theme.text, g.containsMouse || x_.containsMouse ? 0.12 : 0.05) }
                ClippingRectangle {
                    id: face
                    width: 46; height: 46; radius: Theme.r(9); anchors.horizontalCenter: parent.horizontalCenter; y: 6; color: Theme.alpha(Theme.accent, 0.16)
                    Image { anchors.fill: parent; visible: Shelf.picture(f.modelData); source: visible ? f.modelData : ""; sourceSize: Qt.size(120, 120); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    Icon { anchors.centerIn: parent; visible: !Shelf.picture(f.modelData); name: Shelf.icon(f.modelData); size: 24; color: Theme.accent }
                }
                Label { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 } horizontalAlignment: Text.AlignHCenter; text: Shelf.name(f.modelData); font.pixelSize: Theme.px(10); elide: Text.ElideMiddle }
                Grip { id: g; anchors.fill: parent; urls: [f.modelData]; face: face; onClicked: Qt.openUrlExternally(f.modelData) }
                Rectangle {
                    visible: g.containsMouse || x_.containsMouse
                    anchors { right: parent.right; top: parent.top; margins: 2 } width: 18; height: 18; radius: Theme.r(9); color: Theme.ground
                    Icon { anchors.centerIn: parent; name: "close"; size: 12 }
                    MouseArea { id: x_; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Shelf.remove(f.modelData) }
                }
            }
        }
        ColumnLayout {
            spacing: 4
            Rectangle {
                id: all
                visible: Shelf.files.length > 1
                implicitWidth: 62; implicitHeight: 40; radius: Theme.r(12); color: Theme.alpha(Theme.accent, ag.containsMouse ? 0.3 : 0.18)
                Column { anchors.centerIn: parent; Icon { name: "drag_pan"; size: 16; color: Theme.accent; anchors.horizontalCenter: parent.horizontalCenter } Label { text: "All " + Shelf.files.length; font.pixelSize: Theme.px(10); anchors.horizontalCenter: parent.horizontalCenter } }
                Grip { id: ag; anchors.fill: parent; urls: Shelf.files; face: all }
            }
            PillButton { text: "Clear"; implicitHeight: 28; onClicked: Shelf.clear() }
        }
    }
    Flow {       // what can be done with them, if that extra is on
        visible: Shelf.work.length > 0
        Layout.fillWidth: true; spacing: 6
        Repeater { model: Shelf.work; PillButton { required property var modelData; implicitHeight: 28; icon: modelData.icon; text: modelData.name; enabled: Jobs.now === null; onClicked: Shelf.make(modelData) } }
    }
}
