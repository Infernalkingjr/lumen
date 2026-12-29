import QtQuick
import QtQuick.Layouts
import ".."

// Rain, waves, wind, fire and a deep hum, mixed the way you like. It plays on when this is closed
ExtraWindow {
    id: win
    extra: "noise"; title: "Noise mixer"; implicitWidth: 400; implicitHeight: 360
    Component.onCompleted: Noise.make()
    readonly property bool some: Noise.list.some(s => (Noise.loud[s.id] ?? 0) > 0)
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        RowLayout {
            Layout.fillWidth: true; Layout.bottomMargin: 4
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { text: "Noise mixer"; Layout.fillWidth: true; font.family: Theme.big; font.pixelSize: Theme.px(20); font.weight: Font.Bold }
                Label { Layout.fillWidth: true; text: Noise.failed ? "Couldn't make the sounds" : Noise.making ? "Making the sounds, this is only once" : Noise.playing && win.some ? "Plays on when you close this" : "Pull something up"; color: Noise.failed ? Theme.red : Theme.subtext; font.pixelSize: Theme.px(12) }
            }
            IconButton { icon: Noise.playing && win.some ? "pause" : "play_arrow"; active: true; filled: true; implicitWidth: 42; implicitHeight: 42; iconSize: 24; enabled: win.some; opacity: enabled ? 1 : 0.4; onClicked: Noise.playing = !Noise.playing }
        }
        Repeater {
            model: Noise.list
            Slider {
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 42; enabled: Noise.made.includes(modelData.id); opacity: enabled ? 1 : 0.4
                icon: modelData.icon; value: Noise.loud[modelData.id] ?? 0; text: modelData.name
                onMoved: v => Noise.set(modelData.id, v)
                onIconClicked: Noise.set(modelData.id, value > 0 ? 0 : 0.5)
            }
        }
        Item { Layout.fillHeight: true }
    }
}
