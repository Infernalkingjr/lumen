import QtQuick

// Extras: the second thing that's going on. A dot next to the island (seconddot), or the island splits and it gets a half of its own (split).
Rectangle {
    id: second
    property var win
    property Item island
    property var acts: []
    readonly property bool split: Extras.on("split")
    // the focus timer is on the island already, so then an app's is the second. With only one app and a recording, that's the second
    readonly property var act: !(split || Extras.on("seconddot")) || win.wideBar || win.pills ? null : acts[Focus.on ? 0 : 1] ?? null
    readonly property bool there: act !== null && win.mode === "compact" && win.onFocused && !win.sliver
    readonly property color tint: act ? Apps.toneColor(act.tone) : Theme.accent
    readonly property bool hangs: split && win.attached && !win.upright       // it's the same shape as the island then
    readonly property real away: split ? (hangs ? 2 * win.flare + 2 : win.flare + 6) : win.flare + 6
    readonly property real thick: hangs ? win.bar : win.bar - (win.attached ? 6 : 0)
    readonly property real long: split && !win.upright ? row.implicitWidth + 28 : thick
    property real out: there ? 1 : 0         // how far it came out of the island
    Behavior on out { NumberAnimation { duration: Theme.ms(second.split ? 520 : 320); easing.type: second.there ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
    readonly property bool before: Prefs.side === "right" && !win.notch
    width: win.upright ? thick : split ? thick + (long - thick) * Math.min(1, Math.max(0, out)) : thick; height: thick
    radius: Theme.r(height / 2)
    color: hangs ? "transparent" : win.islandColor
    x: win.upright ? (win.east ? win.width - width - (win.attached ? 3 : win.away) + win.slide : (win.attached ? 3 : win.away) - win.slide)
     : before ? island.x - (split ? (width + away) * out - width * 0.5 * (1 - out) : width + away) : island.x + island.width + (split ? away * out - width * (1 - out) : away)
    y: win.upright ? island.y + island.height + away : hangs ? (win.bottom ? win.height - height + win.slide : -win.slide) : win.bottom ? win.height - height - (win.attached ? 3 : win.away) + win.slide : (win.attached ? 3 : win.away) - win.slide
    opacity: split ? (out > 0.02 ? Prefs.opacity : 0) : there ? Prefs.opacity : 0; scale: split || there ? 1 : 0.4; visible: opacity > 0
    z: split ? -1 : 0                // out of it, and back into it
    border.width: Prefs.edge && !hangs ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16)
    Behavior on opacity { enabled: !second.split; NumberAnimation { duration: Theme.ms(200) } }
    Behavior on scale { NumberAnimation { duration: Theme.ms(320); easing.type: Easing.OutBack } }
    // hanging from the edge: past it at the top, and the two little curves
    Item {
        visible: second.hangs; anchors.fill: parent
        transform: Scale { origin.y: second.height / 2; yScale: second.win.bottom ? -1 : 1 }
        Item { anchors.fill: parent; clip: true; Rectangle { y: -second.win.lift; width: parent.width; height: parent.height + second.win.lift; radius: Theme.r(Math.min(second.height / 2, second.win.lift)); color: second.win.islandColor } }
        Flare { visible: second.win.flare > 0; x: -second.win.flare; size: second.win.flare; color: second.win.islandColor }
        Flare { visible: second.win.flare > 0; x: parent.width; size: second.win.flare; color: second.win.islandColor; mirrored: true }
    }
    Ring { visible: !second.wordy && (second.act?.progress ?? -1) >= 0; anchors.centerIn: parent; size: second.thick - 6; line: 2.5; value: second.act?.progress ?? 0; color: second.tint }
    Icon { visible: !second.wordy; anchors.centerIn: parent; name: second.act?.icon || "circle"; size: 15; filled: true; color: second.tint }
    readonly property bool wordy: split && !win.upright
    Row {
        id: row
        visible: second.wordy; anchors.centerIn: parent; spacing: 6; opacity: Math.max(0, Math.min(1, second.out * 2 - 1))
        Ring { anchors.verticalCenter: parent.verticalCenter; visible: (second.act?.progress ?? -1) >= 0; size: 16; line: 2.5; value: second.act?.progress ?? 0; color: second.tint }
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: (second.act?.progress ?? -1) < 0; name: second.act?.icon || "circle"; size: 16; filled: true; color: second.tint }
        Label { anchors.verticalCenter: parent.verticalCenter; text: !second.act ? "" : second.act.until > 0 ? Apps.countdown(second.act) : second.act.title; width: Math.min(implicitWidth, 140); font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
    }
}
