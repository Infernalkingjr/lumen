import QtQuick

// Extras: a thin line along the island's edge for a download, and its outline for an installation. See Loads.qml
Item {
    id: g
    property var win
    property Item flat
    readonly property bool closed: win ? (win.mode === "compact" || win.mode === "hover") && win.bodied : false
    readonly property var down: Loads.downs ? Loads.down : null
    readonly property var inst: Loads.installs ? Loads.install : null
    readonly property real gap: !win ? 0 : win.attached ? 0 : win.away
    opacity: closed ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
    component Part: QtObject {       // from where to where it's lit. Without a number it's a piece that goes round
        property var of
        property real from: !of || of.value >= 0 ? 0 : (of.step % 5) * 0.2
        property real to: !of ? 0 : of.value >= 0 ? of.value : from + 0.2
    }
    Part { id: a; of: g.down }
    Part { id: b; of: g.inst }
    Item {
        id: line
        visible: g.down !== null && g.flat !== null
        readonly property real pad: g.win?.sliver ? 12 : Math.min(g.flat?.radius ?? 0, 24)
        x: (g.flat?.x ?? 0) + pad; width: (g.flat?.width ?? 0) - 2 * pad; height: 2
        y: !g.win || !g.flat ? 0 : g.win.bottom ? g.win.height - g.gap - g.flat.bodyHeight + g.win.slide + under : g.gap + g.flat.bodyHeight - height - g.win.slide - under
        readonly property int under: g.inst ? 4 : 0      // the outline is there then
        Rectangle { anchors.fill: parent; radius: 1; color: Theme.alpha(Theme.text, 0.12) }
        Rectangle { x: parent.width * a.from; width: parent.width * (a.to - a.from); height: parent.height; radius: 1; color: Theme.accent
                    Behavior on x { NumberAnimation { duration: Theme.ms(500); easing.type: Easing.InOutCubic } } Behavior on width { NumberAnimation { duration: Theme.ms(400) } } }
    }
    BatteryLine {
        id: out
        visible: g.inst !== null && !(g.win?.sliver ?? true)
        x: g.flat?.x ?? 0; width: g.flat?.width ?? 1; height: g.flat?.bodyHeight ?? 1
        y: !g.win ? 0 : g.win.bottom ? g.win.height - height - g.gap + g.win.slide : g.gap - g.win.slide
        transform: Scale { origin.y: out.height / 2; yScale: g.win?.attached && g.win.bottom ? -1 : 1 }
        attached: g.win?.attached ?? true; corner: g.flat?.radius ?? 0; flare: g.win?.flare ?? 0; tint: Theme.accent
        start: b.from; value: b.to
        Behavior on value { NumberAnimation { duration: Theme.ms(500); easing.type: Easing.InOutCubic } }
        Behavior on start { NumberAnimation { duration: Theme.ms(500); easing.type: Easing.InOutCubic } }
    }
}
