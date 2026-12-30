import QtQuick

// Extra: the full-width bar in three parts. An island under everything that stands together: what's left of the first space, between them, and right of the last.
Item {
    id: t
    property var win
    property Item row
    property var parts: []           // [x, width] of each
    function look() {
        const out = []; let a = -1, b = -1;
        if (row) for (const c of Array.from(row.children)) {
            if (!c.visible || c instanceof Repeater) continue;
            if (c.stretches === true) { if (a >= 0) out.push([a, b - a]); a = -1; continue }
            if (c.width < 1) continue;
            if (a < 0) a = c.x; b = c.x + c.width;
        }
        if (a >= 0) out.push([a, b - a]);
        if (JSON.stringify(out) !== JSON.stringify(parts)) parts = out;
    }
    Connections { target: t.row; function onPositioned() { t.look() } ignoreUnknownSignals: true }
    onRowChanged: look()
    // a layout doesn't say when it's done, so everything on it is watched
    Repeater { model: t.row ? t.row.children.length : 0; Item { required property int index; readonly property Item of: t.row.children[index] ?? null; readonly property string at: of ? [of.x, of.width, of.visible].join() : ""; onAtChanged: Qt.callLater(t.look) } }
    readonly property int pad: 14
    readonly property int flare: win?.hung && Prefs.corners !== "square" ? 14 : 0
    Repeater {
        model: t.parts.length
        Item {
            id: p
            required property int index
            readonly property var at: t.parts[index] ?? [0, 0]
            // the first and last one end at the edge of the screen when they hang from it
            readonly property bool first: t.win.hung && index === 0 && t.parts.length > 1
            readonly property bool last: t.win.hung && index === t.parts.length - 1 && t.parts.length > 1
            readonly property real from: first ? 0 : (t.row.x + at[0]) - t.pad
            readonly property real to: last ? t.width : t.row.x + at[0] + at[1] + t.pad
            x: from - t.flare; width: to - from + 2 * t.flare; height: t.height; opacity: Prefs.opacity; layer.enabled: Prefs.opacity < 1
            transform: Scale { origin.y: p.height / 2; yScale: t.win.bottom && t.win.hung ? -1 : 1 }
            Item {
                x: t.flare; width: parent.width - 2 * t.flare; height: parent.height; clip: t.win.hung
                Rectangle {
                    readonly property real r: Theme.r(t.win.hung ? Math.min(t.height / 2, 20) : t.height / 2)
                    y: t.win.hung ? -30 : 0; x: p.first ? -30 : 0; width: parent.width + (p.first ? 30 : 0) + (p.last ? 30 : 0); height: parent.height - y; radius: r; color: t.win.islandColor
                    border.width: Prefs.edge && !t.win.hung ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16)
                }
            }
            Flare { visible: t.flare > 0 && !p.first; size: t.flare; color: t.win.islandColor }
            Flare { visible: t.flare > 0 && !p.last; x: parent.width - t.flare; size: t.flare; color: t.win.islandColor; mirrored: true }
        }
    }
}
