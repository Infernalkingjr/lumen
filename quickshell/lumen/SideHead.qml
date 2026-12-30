import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// Extra: the standing island, pointed at: the words that don't fit on it
ColumnLayout {
    property date now
    spacing: 8
    RowLayout {
        Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 8; spacing: 10
        Label { text: Theme.time(parent.parent.now); font.family: Theme.big; font.pixelSize: Theme.px(28); font.weight: Font.Bold; font.features: { "tnum": 1 } }
        Label { text: Qt.formatDateTime(parent.parent.now, "dddd d MMMM"); color: Theme.subtext; Layout.fillWidth: true; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: 5 }
    }
    RowLayout {
        Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 8; spacing: 12
        component Bit: RowLayout { property string icon; property string text; spacing: 5; visible: text !== ""; Icon { name: parent.icon; size: 16; filled: true; color: Theme.subtext } Label { text: parent.text; font.pixelSize: Theme.px(12); Layout.maximumWidth: 120 } }
        Bit { icon: Sys.netIcon; text: Sys.netType === "wifi" ? Sys.ssid : Sys.netType === "ethernet" ? "Wired" : "Off" }
        Bit { icon: Sys.volumeIcon; text: Math.round(Sys.volume * 100) + "%" }
        Bit { icon: Sys.batteryIcon; text: Sys.hasBattery ? Sys.batteryPct + "%" : "" }
        Item { Layout.fillWidth: true }
    }
    Rectangle {
        visible: Play.shown && Play.has
        Layout.fillWidth: true; implicitHeight: 54; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.06)
        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 12 } spacing: 10
            ClippingRectangle { implicitWidth: 34; implicitHeight: 34; radius: Theme.r(10); color: Theme.alpha(Theme.accent, 0.18); Image { anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(68, 68) } Icon { anchors.centerIn: parent; visible: Play.art === ""; name: "music_note"; size: 18; color: Theme.accent } }
            ColumnLayout { spacing: 0; Label { text: Play.title; font.weight: Font.DemiBold; Layout.fillWidth: true } Label { visible: text !== ""; text: Play.artist; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true } }
            IconButton { icon: Play.playing ? "pause" : "play_arrow"; onClicked: Play.player?.togglePlaying() }
        }
    }
}
