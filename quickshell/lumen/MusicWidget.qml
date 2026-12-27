import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

RowLayout {
    id: w
    spacing: 14
    ClippingRectangle {
        implicitWidth: 72; implicitHeight: 72; radius: 16; color: Theme.alpha(Theme.accent, 0.18)
        Icon { anchors.centerIn: parent; name: "music_note"; size: 28; color: Theme.accent }
        Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(144, 144) }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Label { text: Play.title; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
        Label { text: Play.artist; visible: text !== ""; color: Theme.subtext; font.pixelSize: 12; Layout.fillWidth: true }
        RowLayout {
            visible: Play.has
            spacing: 4
            Rectangle {
                Layout.fillWidth: true; Layout.rightMargin: 6
                implicitHeight: 4; radius: 2; color: Theme.alpha(Theme.text, 0.14)
                visible: Play.timed
                Rectangle { height: parent.height; radius: 2; color: Theme.accent
                            width: parent.width * Play.part }
            }
            Item { visible: !Play.timed; Layout.fillWidth: true }
            IconButton { icon: "skip_previous"; implicitWidth: 28; implicitHeight: 28; onClicked: Play.previous() }
            IconButton { icon: Play.playing ? "pause" : "play_arrow"; filled: true; active: true; implicitWidth: 30; implicitHeight: 30; onClicked: Play.toggle() }
            IconButton { icon: "skip_next"; implicitWidth: 28; implicitHeight: 28; onClicked: Play.next() }
        }
    }
}
