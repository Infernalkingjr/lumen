import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "../BindRules.js" as Rules

// Hold Super for a moment and every shortcut is on the screen until it's let go. Super with another key does what it always did.
Scope {
    id: root
    property bool open: false
    readonly property string stop: "if _lumen_sheet then _lumen_sheet:remove() _lumen_sheet = nil end "
    readonly property string start: stop + `local n, shown = 0, false
        _lumen_sheet = hl.on("input.keyboard.key", function(code, _, down) down = down == 1 or down == true n = n + 1
            if shown then shown = false hl.dispatch(hl.dsp.event("lumen:sheet:off")) end
            if down and (code == 133 or code == 134) then local mine, p = n, hl.get_cursor_pos()
                hl.timer(function() local q = hl.get_cursor_pos() if n == mine and p and q and math.abs(p.x - q.x) + math.abs(p.y - q.y) < 8 then shown = true hl.dispatch(hl.dsp.event("lumen:sheet:on")) end end, { timeout = ${Extras.opt("sheet", "wait")}, type = "oneshot" }) end end)`
    onStartChanged: Binds.run(start)
    Component.onCompleted: Binds.run(start)
    Component.onDestruction: Binds.run(stop)
    Connections { target: Binds; function onReloaded() { Binds.run(root.start) } function onTold(what, rest) { if (what === "sheet") root.open = rest === "on" } }
    Connections { target: Action; function onAsked(what) { if (what === "sheet") root.open = !root.open } }

    // what's really bound now, under the names Lumen's list has for it
    readonly property var groups: {
        const by = {}, seen = {}, sec = {};
        for (const b of Binds.listed) sec[Rules.id(b.keys)] = b;
        const add = (g, key, name) => { const i = Rules.id(key); if (seen[i] || !name) return; seen[i] = true; (by[g] = by[g] || []).push({ parts: Rules.parts(key), name: name }) };
        for (const id in Binds.wants) if (!Binds.trouble[id]) add("Extras", Binds.wants[id].key, Binds.wants[id].desc);
        for (const b of Binds.all) add(sec[b.id]?.section ?? "Other", b.key, b.desc || sec[b.id]?.desc || "");
        const l = Object.keys(by).map(g => ({ head: g, rows: by[g] })), order = [...new Set(Binds.listed.map(b => b.section))];
        return l.sort((a, b) => (order.indexOf(a.head) + 1 || 99) - (order.indexOf(b.head) + 1 || 99));
    }
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: Theme.alpha(Theme.bg, 0.93); mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-sheet"
            // as many columns as it takes, and smaller when that's too many
            readonly property var lines: { const o = []; for (const g of root.groups) { o.push({ head: g.head }); for (const r of g.rows) o.push(r) } return o }
            readonly property int cols: Math.max(1, Math.min(Math.floor(width / 330), Math.ceil(lines.length / Math.floor((height - 90) / 27))))
            readonly property int per: Math.ceil(lines.length / cols) + 1
            readonly property real tall: Math.min(27, (height - 90) / per)
            Label { visible: win.lines.length === 0; anchors.centerIn: parent; text: "No shortcuts with a name"; color: Theme.subtext }
            Row {
                anchors.centerIn: parent; spacing: 28
                Repeater {
                    model: win.cols
                    Column {
                        id: col
                        required property int index
                        width: Math.min(420, (win.width - 80) / win.cols - 28)
                        Repeater {
                            model: win.lines.slice(col.index * win.per, (col.index + 1) * win.per)
                            Item {
                                id: line
                                required property var modelData
                                width: col.width; height: win.tall
                                Label { visible: line.modelData.head !== undefined; anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 3 } text: line.modelData.head ?? ""; color: Theme.accent; font.pixelSize: Math.min(Theme.px(12), win.tall * 0.55); font.weight: Font.Bold }
                                Label { visible: !line.modelData.head; anchors { left: parent.left; right: keys.left; rightMargin: 8; verticalCenter: parent.verticalCenter } text: line.modelData.name ?? ""; font.pixelSize: Math.min(Theme.px(12), win.tall * 0.55) }
                                KeyCaps { id: keys; anchors { right: parent.right; verticalCenter: parent.verticalCenter } parts: line.modelData.parts ?? []; scale: Math.min(1, win.tall / 28); transformOrigin: Item.Right }
                            }
                        }
                    }
                }
            }
        }
    }
}
