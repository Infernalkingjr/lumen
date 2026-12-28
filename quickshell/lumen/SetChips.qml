import QtQuick
import QtQuick.Layouts

// A few choices next to each other: [{ v, name }]
RowLayout {
    id: chips
    property var options             // [{ v, name }]
    property var value
    signal picked(var v)
    spacing: 4
    Repeater {
        model: chips.options
        Rectangle {
            id: chip
            required property var modelData
            readonly property bool on: chips.value === modelData.v
            implicitWidth: Math.max(46, t.implicitWidth + 24); implicitHeight: 28; radius: Theme.r(14)
            color: on ? Theme.accent : Theme.alpha(Theme.text, hov.hovered ? 0.12 : 0.06)
            Label { id: t; anchors.centerIn: parent; text: chip.modelData.name; font.pixelSize: Theme.px(12); font.weight: Font.Medium; color: chip.on ? Theme.accentFg : Theme.text }
            HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: chips.picked(chip.modelData.v) }
        }
    }
}
