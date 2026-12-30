import QtQuick
import QtQuick.Layouts

// Quick-settings toggle tile.
Rectangle {
    id: t
    property string icon
    property string title
    property string subtitle
    property bool on: false
    property bool more: false        // an arrow on the right that opens the rest
    property color tint: Theme.accent
    property color ink: Theme.accentFg
    property bool tinted: false      // its colour also shows while it's off
    signal opened()
    signal clicked()
    implicitHeight: 50
    radius: Theme.r(Theme.radiusSmall + 4)
    color: tinted ? on ? tint : Theme.alpha(tint, ma.containsMouse ? 0.68 : 0.55) : Theme.hollow && (Theme.hollow === "all" || !on) ? Theme.alpha(Theme.text, ma.containsMouse && !on ? 0.08 : 0) : on ? tint : ma.containsMouse ? Theme.alpha(Theme.text, 0.12) : Theme.alpha(Theme.text, 0.07)
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    scale: ma.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }

    Dress { kind: "tile"; fill: t.color; down: ma.pressed; on: t.on }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: e => e.button === Qt.RightButton && t.more ? t.opened() : t.clicked() }
    RowLayout {
        anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
        spacing: 10
        Icon { name: t.icon; size: 21; filled: t.on; color: t.on ? t.ink : Theme.text }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Label { text: t.title; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; color: t.on ? t.ink : Theme.text; Layout.fillWidth: true }
            Label {
                text: t.subtitle; visible: text !== ""; font.pixelSize: Theme.px(11); Layout.fillWidth: true
                color: t.on ? Theme.alpha(t.ink, 0.75) : t.tinted ? Theme.text : Theme.subtext
            }
        }
        IconButton { visible: t.more && (t.tinted || !Prefs.original); implicitWidth: 28; implicitHeight: 28; icon: "chevron_right"; iconColor: t.on ? t.ink : Theme.text; onClicked: t.opened() }
    }
}
