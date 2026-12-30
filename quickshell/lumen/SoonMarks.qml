import QtQuick

// Extra: the next hour along the island's edge, from left (now) to right, with a mark for each thing
Item {
    id: m
    property var win
    property Item flat
    readonly property real pad: flat ? Math.min(flat.radius, 24) + 2 : 20
    opacity: win && win.mode === "compact" && !win.sliver ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
    Repeater {
        model: Soon.list
        Rectangle {
            required property var modelData
            width: 5; height: 3; radius: 1.5; color: Soon.tint(modelData)
            x: (m.flat?.x ?? 0) + m.pad + ((m.flat?.width ?? 0) - 2 * m.pad) * modelData.min / 60 - width / 2
            y: !m.flat || !m.win ? 0 : (m.win.bottom ? m.win.height - (m.win.attached ? 0 : m.win.away) - m.flat.bodyHeight + 2 + m.win.slide : (m.win.attached ? 0 : m.win.away) + m.flat.bodyHeight - 5 - m.win.slide)
        }
    }
}
