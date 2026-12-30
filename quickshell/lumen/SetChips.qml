import QtQuick
import QtQuick.Layouts

// A few choices next to each other: [{ v, name }]
RowLayout {
    id: chips
    property var options             // [{ v, name }]
    property var value
    signal picked(var v)
    property Item last: null         // the one that was picked before
    spacing: 4
    Repeater {
        model: chips.options
        Rectangle {
            id: chip
            required property var modelData
            readonly property bool on: chips.value === modelData.v
            implicitWidth: Math.max(46, t.implicitWidth + 24); implicitHeight: 28; radius: Theme.r(14)
            z: on ? -1 : 0
            color: on ? Motion.on ? "transparent" : Theme.accent : Theme.alpha(Theme.text, hov.hovered ? 0.12 : 0.06)
            // Smooth: the colour slides over from the last one, under the others
            onOnChanged: if (on) { if (Motion.on && chips.last) { fill.x = chips.last.x - x; fill.wide = chips.last.width - width; slide.restart() } chips.last = chip }
            Component.onCompleted: if (on) chips.last = chip
            Rectangle {
                id: fill
                property real wide: 0
                visible: Motion.on && chip.on; width: chip.width + wide; height: chip.height; radius: chip.radius; color: Theme.accent
                ParallelAnimation { id: slide; NumberAnimation { target: fill; property: "x"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint } NumberAnimation { target: fill; property: "wide"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint } }
            }
            Label { id: t; anchors.centerIn: parent; text: chip.modelData.name; font.pixelSize: Theme.px(12); font.weight: Font.Medium; color: chip.on ? Theme.accentFg : Theme.text }
            HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: chips.picked(chip.modelData.v) }
        }
    }
}
