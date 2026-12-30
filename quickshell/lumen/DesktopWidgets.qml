import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Widgets on the wallpaper, under every window (main screen only). Drag one to
// move it, right-click it to change how it looks. While tiled or fullscreen
// windows cover the wallpaper, nothing in here polls or ticks.
Variants {
    model: (Desktop.on || Zen.alone) && !Game.on && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "lumen-widgets"
        WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        property bool typing: false   // the to-do widget's text box is in use

        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property var workspace: monitor?.activeWorkspace ?? null
        readonly property bool covered: (workspace?.hasFullscreen ?? false)
            || (workspace?.toplevels.values.some(t => t.lastIpcObject.floating === false) ?? false)
        Binding { target: Desktop; property: "covered"; value: win.covered; restoreMode: Binding.RestoreNone }
        // Quickshell only learns if a window floats when asked, so ask when that may have changed.
        Connections {
            target: Hyprland
            function onRawEvent(e) { if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode"].includes(e.name)) ask.restart() }
        }
        Timer { id: ask; interval: 150; onTriggered: Hyprland.refreshToplevels() }
        Component.onCompleted: Hyprland.refreshToplevels()

        // clicks and blur only where a widget is
        Region { id: clickRegion; regions: clicks.instances }
        Variants { id: clicks; model: win.frames; Region { required property var modelData; item: modelData } }
        // (all of it during a drag, or the compositor lets go when the mouse gets ahead)
        property bool dragging: false
        mask: dragging || lookMenu.wid !== "" ? null : clickRegion   // (or while the menu is open, so a click beside it closes it)
        Region { id: blurRegion; regions: blurs.instances }
        Variants { id: blurs; model: win.frames.filter(f => f.card); Region { required property var modelData; item: modelData; radius: modelData.blurRadius } }
        BackgroundEffect.blurRegion: blurRegion

        property var frames: []
        function track() {
            const f = [];
            for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it) f.push(it) }
            frames = f;
        }
        Repeater {
            id: rep
            model: ScriptModel { values: Zen.alone ? ["music"] : Desktop.all.filter(w => Desktop.isOn(w.id) && !(Desktop.stack.includes(w.id) && Desktop.stacks(w.id))).map(w => w.id) }
            onItemAdded: Qt.callLater(win.track)
            onItemRemoved: Qt.callLater(win.track)
            WidgetFrame {
                required property string modelData
                wid: modelData
                area: win.contentItem
                onTyping: v => win.typing = v
                onMenu: (x, y) => lookMenu.open(wid, x, y)
                onDraggingChanged: win.dragging = dragging
                others: win.frames
                onGuides: l => lines.model = l
                onHeightChanged: if (Date.now() - (win.fresh[wid] ?? 0) < 60000) { room.ids = [...room.ids, wid]; room.restart() }
            }
        }

        Repeater { id: lines; model: []; Rectangle { required property var modelData; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; color: Theme.accent; z: 5 } }

        // ---------- a widget that grew or appeared moves to the nearest free spot ----------
        property var fresh: ({})     // widget id → when it was last changed; it may still grow while it loads
        Connections { target: Desktop; function onLooked(id) { for (const i of id ? [id] : Desktop.builtin.map(w => w.id)) win.fresh[i] = Date.now(); room.ids = id ? [...room.ids, id] : Desktop.builtin.map(w => w.id); room.restart() } }
        Connections { target: Desktop; function onArranged() { win.fresh = {}; room.stop(); room.ids = [] } }
        Connections {
            target: Layouts
            function onMeasure() { for (const f of win.frames) Layouts.sizes[f.wid] = [f.x, f.y, f.width, f.height].map(Math.round); Layouts.screen = [win.width, win.height] }
        }
        Timer {
            id: room
            property var ids: []
            interval: 120
            onTriggered: {
                const gap = 16, area = win.contentItem, moving = win.frames.filter(f => ids.includes(f.wid)), fixed = win.frames.filter(f => !ids.includes(f.wid));
                ids = [];
                const free = (f, x, y) => fixed.every(o => x >= o.x + o.width + gap || o.x >= x + f.width + gap || y >= o.y + o.height + gap || o.y >= y + f.height + gap);
                for (const f of moving) {
                    if (f.width && !free(f, f.x, f.y)) {
                        let best = null;
                        // the same column first, so things stay in line
                        const xs = [f.x], ys = [];
                        for (let x = 16; x <= area.width - f.width - 16; x += 16) xs.push(x);
                        for (let y = 48; y <= area.height - f.height - 16; y += 8) ys.push(y);
                        for (const x of xs)
                            for (const y of ys) {
                                const d = Math.hypot((x - f.x) * 2, y - f.y);
                                if ((!best || d < best[0]) && free(f, x, y)) best = [d, x, y];
                            }
                        if (best) Desktop.place(f.wid, best[1], best[2]);
                    }
                    fixed.push(f);
                }
            }
        }

        // ---------- right-click ----------
        MouseArea { anchors.fill: parent; visible: lookMenu.wid !== ""; acceptedButtons: Qt.AllButtons; onPressed: lookMenu.wid = "" }
        onCoveredChanged: lookMenu.wid = ""
        Rectangle {
            id: lookMenu
            property string wid: ""
            readonly property bool looks: Desktop.builtin.some(w => w.id === wid)
            function open(id, px, py) { wid = id; x = Math.max(8, Math.min(win.width - width - 8, px)); y = Math.max(44, Math.min(win.height - height - 8, py)) }
            visible: wid !== ""
            z: 10
            width: 190; height: rows.implicitHeight + 12
            radius: 16; color: Theme.bg; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
            MouseArea { anchors.fill: parent }
            Column {
                id: rows
                x: 6; y: 6; width: parent.width - 12
                Repeater {
                    model: lookMenu.looks ? Desktop.looks : []
                    MenuRow {
                        required property var modelData
                        icon: Desktop.look(lookMenu.wid) === modelData.id ? "check" : ""
                        text: modelData.name
                        onPicked: { const w = lookMenu.wid; lookMenu.wid = ""; Desktop.setLook(w, modelData.id) }
                    }
                }
                Rectangle { visible: lookMenu.looks; width: parent.width; height: 1; color: Theme.alpha(Theme.text, 0.1) }
                MenuRow { visible: lookMenu.looks; icon: "select_all"; text: "All widgets like this"; onPicked: { const l = Desktop.look(lookMenu.wid); lookMenu.wid = ""; Desktop.setLooks(l) } }
                MenuRow { visible: Desktop.stacks(lookMenu.wid); icon: "stacks"; text: "Put on the stack"; onPicked: { const w = lookMenu.wid; lookMenu.wid = ""; Desktop.setStack([...Desktop.stack.filter(s => s !== w), w]) } }
                MenuRow {
                    readonly property string upper: lookMenu.wid === "stack" ? win.frames.find(f => f.wid === "stack")?.inside?.now ?? "" : ""
                    visible: upper !== ""; icon: "move_up"; text: "Take " + (Desktop.all.find(w => w.id === upper)?.name ?? "it") + " off"
                    onPicked: { const w = upper; lookMenu.wid = ""; Desktop.setStack(Desktop.stack.filter(s => s !== w)); Desktop.looked(w) }
                }
                MenuRow { icon: "visibility_off"; text: "Hide"; onPicked: { const w = lookMenu.wid; lookMenu.wid = ""; Desktop.setOn(w, false) } }
                MenuRow { icon: "tune"; text: "Widget settings"; onPicked: { lookMenu.wid = ""; Lumen.openStudio("widgets") } }
            }
        }
    }
}
