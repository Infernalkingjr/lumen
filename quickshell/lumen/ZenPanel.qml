import QtQuick
import QtQuick.Layouts
import Quickshell

// Zen's card in the island. Right after turning it on it goes away by itself, unless the mouse is on it
Item {
    id: root
    implicitWidth: 420
    implicitHeight: col.implicitHeight + 36
    focus: true
    HoverHandler { id: hov; onHoveredChanged: if (hovered) Zen.fresh = false }
    Timer { interval: 9000; running: Zen.on && Zen.fresh && !hov.hovered; onTriggered: { Zen.fresh = false; if (Lumen.panel === "zen") Lumen.close() } }
    Component.onDestruction: Zen.fresh = false
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property int min: Math.max(0, Math.floor((clock.date.getTime() - Zen.since) / 60000))
    component Line: RowLayout {
        property string icon
        property string text
        property bool on
        signal toggled()
        Layout.fillWidth: true; spacing: 12
        Icon { name: parent.icon; size: 19; color: Theme.subtext }
        Label { text: parent.text; Layout.fillWidth: true }
        Switch { on: parent.on; onToggled: parent.toggled() }
    }
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12
        RowLayout {
            Layout.fillWidth: true; spacing: 12
            Icon { name: "spa"; size: 28; filled: true; color: "#5fb98a" }
            ColumnLayout {
                spacing: 0; Layout.fillWidth: true
                Label { text: Zen.name; font.pixelSize: Theme.px(18); font.weight: Font.Bold }
                Label {
                    Layout.fillWidth: true; color: Theme.subtext; font.pixelSize: Theme.px(12)
                    text: !Zen.on ? "Off" : Focus.on ? Focus.clock + " on the timer" : root.min < 1 ? "Just started" : root.min < 60 ? root.min + " min" : Math.floor(root.min / 60) + " h " + root.min % 60 + " min"
                }
            }
            IconButton { icon: "settings"; onClicked: Lumen.openSettings("zen") }
            PillButton { text: Zen.on ? "Leave" : "Start"; primary: !Zen.on; onClicked: Zen.toggle() }
        }
        Rectangle {
            visible: Zen.on && Play.has
            Layout.fillWidth: true; implicitHeight: music.implicitHeight + 24; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
            MusicWidget { id: music; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 } }
        }
        Line { visible: Zen.on; icon: "wallpaper"; text: "Calm wallpaper"; on: Zen.calmWall; onToggled: Zen.calmWall = !Zen.calmWall }
        Line { visible: Zen.on; icon: "volume_off"; text: "Other apps are silent"; on: Zen.muting; onToggled: Zen.muting = !Zen.muting }
        RowLayout {
            visible: Zen.on
            Layout.fillWidth: true; spacing: 8
            Icon { name: "timer"; size: 19; color: Theme.subtext; Layout.rightMargin: 4 }
            Label { text: "Focus timer"; Layout.fillWidth: true }
            Repeater { model: Focus.on ? [] : [25, 50]; PillButton { required property int modelData; implicitHeight: 28; text: modelData + " min"; onClicked: Focus.start(modelData) } }
            PillButton { visible: Focus.on; implicitHeight: 28; text: "Stop"; onClicked: Focus.stop() }
        }
    }
}
