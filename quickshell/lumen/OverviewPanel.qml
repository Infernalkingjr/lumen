import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

// Every workspace at once, with live windows. Click a window to go to it, drag
// it onto another workspace to move it, middle-click to close it. Arrows, Enter
// and the number keys work too. The previews only run while this is open.
// Idea from end-4's dots-hyprland overview; written from scratch for Lumen.
Item {
    id: ov
    readonly property var monitor: Hyprland.focusedMonitor
    readonly property int current: monitor?.activeWorkspace?.id ?? 1
    readonly property var wins: Hyprland.toplevels.values.filter(t => (t.workspace?.id ?? 0) > 0 && t.lastIpcObject.size !== undefined)
    readonly property int count: Math.min(10, Math.max(5, current, ...wins.map(t => t.workspace.id)))
    readonly property int cols: 5
    readonly property real gap: 10
    readonly property real tileW: Math.min(236, ((monitor?.width ?? 1920) / (monitor?.scale ?? 1) - 120) / cols - gap)
    readonly property real ratio: tileW / ((monitor?.width ?? 1920) / (monitor?.scale ?? 1))
    readonly property real tileH: (monitor?.height ?? 1080) / (monitor?.scale ?? 1) * ratio
    property int picked: current
    property int dropOn: 0       // workspace under the window being dragged

    implicitWidth: cols * tileW + (cols - 1) * gap + 28
    implicitHeight: Math.ceil(count / cols) * (tileH + gap) - gap + 28 + bar

    function go(id) { Lumen.closeThen("hl.dsp.focus({ workspace = " + id + " })") }
    function tileAt(x, y) {
        const c = Math.floor((x - 14) / (tileW + gap)), r = Math.floor((y - 14 - bar) / (tileH + gap)), id = r * cols + c + 1;
        return c >= 0 && c < cols && r >= 0 && id >= 1 && id <= count ? id : 0;
    }
    function tileX(id) { return 14 + ((id - 1) % cols) * (tileW + gap) }
    function tileY(id) { return 14 + bar + Math.floor((id - 1) / cols) * (tileH + gap) }

    // typing finds windows: the others go pale, and Enter goes to the first one
    readonly property bool finds: Extras.on("findwindow")
    property string query: ""
    readonly property var hits: { const w = query.toLowerCase().split(/\s+/).filter(x => x); return !w.length ? [] : wins.filter(t => { const s = (Hidden.name(t) + " " + t.title).toLowerCase(); return w.every(x => s.includes(x)) }).sort((a, b) => (a.lastIpcObject.focusHistoryID ?? 99) - (b.lastIpcObject.focusHistoryID ?? 99)) }
    property int hit: 0
    onQueryChanged: hit = 0
    function goWin(t) { if (t) Lumen.closeThen("hl.dsp.focus({ window = \"address:0x" + t.address + "\" })") }
    readonly property real bar: query ? 40 : 0
    Component.onCompleted: { Hyprland.refreshToplevels(); forceActiveFocus() }
    Timer { id: refresh; interval: 120; onTriggered: Hyprland.refreshToplevels() }
    focus: true
    Keys.onPressed: e => {
        if (finds) {
            const c = e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) ? "" : e.text, n = hits.length;
            e.accepted = true;
            if (e.key === Qt.Key_Backspace && query) { query = query.slice(0, -1); return }
            if (e.key === Qt.Key_Escape && query) { query = ""; return }
            if (query && n && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { goWin(hits[hit]); return }
            if (query && n && [Qt.Key_Tab, Qt.Key_Right, Qt.Key_Down, Qt.Key_Left, Qt.Key_Up].includes(e.key)) { hit = (hit + ([Qt.Key_Left, Qt.Key_Up].includes(e.key) ? n - 1 : 1)) % n; return }
            if (c > " " && !(query === "" && /[0-9]/.test(c)) || c === " " && query) { query += c; return }
        }
        const step = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -cols, [Qt.Key_Down]: cols, [Qt.Key_Tab]: 1 }[e.key];
        if (step !== undefined) { if (picked + step >= 1 && picked + step <= count) picked += step }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) go(picked);
        else if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9) go(e.key === Qt.Key_0 ? 10 : e.key - Qt.Key_0);
        else return;
        e.accepted = true;
    }

    RowLayout {
        visible: ov.query !== ""; x: 22; y: 12; width: parent.width - 44; height: 32
        Icon { name: "search"; size: 19; color: Theme.accent }
        Label { text: ov.query; font.pixelSize: Theme.px(16); Layout.fillWidth: true }
        Label { text: ov.hits.length ? Hidden.name(ov.hits[ov.hit]) + "   Enter" : "No window like that"; color: Theme.muted; font.pixelSize: Theme.px(11) }
    }
    Repeater {
        model: ov.count
        Rectangle {
            required property int index
            readonly property int wsId: index + 1
            readonly property bool lit: ov.dropOn ? ov.dropOn === wsId : ov.picked === wsId
            x: ov.tileX(wsId); y: ov.tileY(wsId)
            width: ov.tileW; height: ov.tileH
            radius: Theme.r(14)
            color: Theme.alpha(Theme.text, tm.containsMouse || lit ? 0.1 : 0.05)
            border.width: lit ? 2 : 1
            border.color: lit ? Theme.accent : Theme.alpha(Theme.text, 0.08)
            Label { anchors.centerIn: parent; text: parent.wsId; font.pixelSize: Theme.px(34); font.weight: Font.Bold
                    color: Theme.alpha(Theme.text, parent.wsId === ov.current ? 0.3 : 0.12) }
            Label { visible: text !== ""; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 } horizontalAlignment: Text.AlignHCenter; text: Spaces.name(parent.wsId); font.pixelSize: Theme.px(11); font.weight: Font.DemiBold; color: Theme.subtext }
            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ov.go(parent.wsId) }
        }
    }

    Repeater {
        model: ScriptModel { values: ov.wins }
        Item {
            id: w
            required property var modelData
            readonly property var ipc: modelData.lastIpcObject
            readonly property int ws: modelData.workspace?.id ?? 1
            readonly property string address: "address:0x" + modelData.address
            // a little inside the tile, wherever the window really is
            readonly property real homeX: ov.tileX(ws) + Math.max(3, Math.min(ov.tileW - width - 3, (ipc.at[0] - (ov.monitor?.x ?? 0)) * ov.ratio))
            readonly property real homeY: ov.tileY(ws) + Math.max(3, Math.min(ov.tileH - height - 3, (ipc.at[1] - (ov.monitor?.y ?? 0)) * ov.ratio))
            visible: ws <= ov.count
            x: homeX; y: homeY
            z: drag.active ? 10 : ipc.floating ? 2 : 1
            width: Math.max(24, Math.min(ov.tileW - 6, ipc.size[0] * ov.ratio))
            height: Math.max(18, Math.min(ov.tileH - 6, ipc.size[1] * ov.ratio))
            scale: drag.active ? 0.9 : 1
            readonly property int hitAt: ov.query ? ov.hits.indexOf(modelData) : -2      // -1: not what's looked for
            opacity: hitAt === -1 ? 0.2 : 1
            Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }

            ClippingRectangle {
                anchors.fill: parent
                radius: Theme.r(7)
                color: Theme.surface2
                ScreencopyView { id: shot; anchors.fill: parent; captureSource: w.modelData.wayland; live: true }
                Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.text, 0.14); visible: hov.hovered }
            }
            Rectangle { anchors.fill: parent; radius: Theme.r(7); color: "transparent"; border.width: w.hitAt >= 0 && w.hitAt === ov.hit ? 2 : 1
                        border.color: hov.hovered || drag.active || w.hitAt >= 0 && w.hitAt === ov.hit ? Theme.accent : Theme.alpha(Theme.text, 0.14) }
            IconImage {
                anchors.centerIn: parent
                implicitSize: Math.min(30, w.height * 0.5)
                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(w.ipc.class ?? "")?.icon ?? w.ipc.class ?? "", "application-x-executable")
                opacity: shot.hasContent && !hov.hovered ? 0 : 1
            }
            HoverHandler { id: hov; cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor }
            TapHandler { onTapped: { Lumen.closeThen("hl.dsp.focus({ window = \"" + w.address + "\" })") } }
            TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: { Lumen.dispatch("hl.dsp.window.close({ window = \"" + w.address + "\" })"); refresh.restart() } }
            DragHandler {
                id: drag
                onCentroidChanged: if (active) ov.dropOn = ov.tileAt(centroid.scenePosition.x - ov.mapToItem(null, 0, 0).x, centroid.scenePosition.y - ov.mapToItem(null, 0, 0).y)
                onActiveChanged: {
                    if (active) return;
                    if (ov.dropOn && ov.dropOn !== w.ws)
                        Lumen.dispatch("hl.dsp.window.move({ workspace = \"" + ov.dropOn + "\", follow = false, window = \"" + w.address + "\" })");
                    ov.dropOn = 0;
                    w.x = Qt.binding(() => w.homeX); w.y = Qt.binding(() => w.homeY);
                    refresh.restart();
                }
            }
        }
    }
}
