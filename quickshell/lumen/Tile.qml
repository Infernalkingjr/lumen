import QtQuick
import QtQuick.Layouts

// Quick-settings toggle tile.
Rectangle {
    id: t
    property string icon
    property string title
    property string subtitle
    property bool on: false
    signal clicked()
    implicitHeight: 50
    radius: Theme.radiusSmall + 4
    color: on ? Theme.accent : ma.containsMouse ? Theme.alpha(Theme.text, 0.12) : Theme.alpha(Theme.text, 0.07)
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    scale: ma.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }

    RowLayout {
        anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
        spacing: 10
        Icon { name: t.icon; size: 21; filled: t.on; color: t.on ? Theme.accentFg : Theme.text }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Label { text: t.title; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; color: t.on ? Theme.accentFg : Theme.text; Layout.fillWidth: true }
            Label {
                text: t.subtitle; visible: text !== ""; font.pixelSize: Theme.px(11); Layout.fillWidth: true
                color: t.on ? Theme.alpha(Theme.accentFg, 0.75) : Theme.subtext
            }
        }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.clicked() }
}
