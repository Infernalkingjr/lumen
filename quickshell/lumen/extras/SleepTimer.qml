import QtQuick
import QtQuick.Layouts
import ".."

// The sleep timer's window. It goes on when this is closed (Winddown.qml), and the music card has a moon for it too
ExtraWindow {
    id: win
    extra: "sleeptimer"; title: "Sleep timer"; implicitWidth: 380; implicitHeight: 190
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        RowLayout {
            spacing: 14
            Icon { name: "bedtime"; size: 34; filled: Winddown.on; color: Winddown.on ? Theme.accent : Theme.subtext }
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: !Winddown.on ? "Sleep timer" : Winddown.song ? "After this song" : Winddown.left + " left"; font.family: Theme.big; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true }
                Label { text: !Play.has ? "Play something first" : Winddown.on ? "It gets quieter for the last half minute, then stops" : Play.title; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
            }
        }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater { model: [15, 30, 45, 60, 90, 0]; PillButton { required property int modelData; enabled: Play.has; text: modelData ? modelData + " min" : "This song"; onClicked: Winddown.start(modelData) } }
            PillButton { visible: Winddown.on; text: "Turn off"; danger: true; onClicked: Winddown.stop() }
        }
        Item { Layout.fillHeight: true }
    }
}
