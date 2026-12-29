import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import ".."

// The song as a record, turning while it plays. The needle moves in as the song goes on. A click on it plays or pauses.
RowLayout {
    id: w
    spacing: 16
    readonly property bool turning: Play.playing && !Desktop.covered && !Sys.locked && !LowPower.on
    property real turn: 0
    Timer { interval: 40; repeat: true; running: w.turning; onTriggered: w.turn = (w.turn + 8) % 360 }     // 33 times a minute, in steps: smoother means drawing the screen again 60 times a second
    Item {
        implicitWidth: 172; implicitHeight: 152
        Item {
            id: disc
            y: 4; width: 144; height: 144
            rotation: w.turn
            Rectangle { anchors.fill: parent; radius: 72; color: "#101012"; border.width: 1; border.color: Theme.alpha(Theme.text, 0.14) }
            Repeater { model: 7; Rectangle { required property int index; anchors.centerIn: parent; width: 136 - index * 10; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: index % 3 ? "#1b1b1f" : "#26262b" } }
            // light on the grooves, or a plain black circle wouldn't look like it turns
            Repeater { model: [20, 200]; Rectangle { required property int modelData; anchors.centerIn: parent; width: 136; height: 2; rotation: modelData; opacity: 0.16; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "white" } GradientStop { position: 0.3; color: "transparent" } GradientStop { position: 1; color: "transparent" } } } }
            ClippingRectangle {
                anchors.centerIn: parent; width: 62; height: 62; radius: 31; color: Theme.accent
                Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(124, 124) }
                Rectangle { visible: Play.art === ""; x: 28; y: 8; width: 6; height: 6; radius: 3; color: Theme.accentFg }
            }
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.bg }
        }
        // the arm
        Item {
            x: 150; y: 14
            rotation: !Play.has ? 0 : Play.playing ? 17 + 21 * Play.part : 4
            Behavior on rotation { NumberAnimation { duration: Theme.ms(600); easing.type: Easing.InOutQuad } }
            transformOrigin: Item.TopLeft
            Rectangle { x: -2; y: 0; width: 4; height: 92; radius: 2; color: Theme.subtext }
            Rectangle { x: -5; y: 86; width: 10; height: 20; radius: 3; color: Theme.text }
            Rectangle { x: -10; y: -10; width: 20; height: 20; radius: 10; color: Theme.surface2; border.width: 2; border.color: Theme.subtext }
        }
        MouseArea { anchors.fill: parent; enabled: Play.has; cursorShape: Qt.PointingHandCursor; onClicked: Play.toggle() }
    }
    ColumnLayout {
        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
        Label { text: Play.title; font.pixelSize: 14; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
        Label { text: Play.artist; visible: text !== ""; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true }
        RowLayout {
            visible: Play.has; spacing: 2; Layout.topMargin: 6
            IconButton { icon: "skip_previous"; implicitWidth: 28; implicitHeight: 28; onClicked: Play.previous() }
            IconButton { icon: "skip_next"; implicitWidth: 28; implicitHeight: 28; onClicked: Play.next() }
        }
    }
}
