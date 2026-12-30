import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

// How your screens stand at home and at school. Each one is remembered with the screens that are in it, and comes back when those are
Scope {
    id: root
    property var saved: []           // [{ name, screens: [{ id, mode, scale, turn, x, y, off }] }]
    property var now: []             // the same, as it is
    property bool changed: false     // screens came or went
    readonly property bool auto: Extras.opt("screensetups", "auto")
    readonly property string who: now.map(s => s.id).sort().join("\n")
    readonly property var fits: saved.filter(s => s.screens.map(x => x.id).sort().join("\n") === who)
    function ok(s) { return s && typeof s.id === "string" && s.id.length < 200 && /^\d{2,5}x\d{2,5}@\d{1,4}(\.\d+)?$/.test(s.mode) && s.scale >= 0.25 && s.scale <= 8 && Number.isInteger(s.turn) && s.turn >= 0 && s.turn < 8 && Number.isInteger(s.x) && Number.isInteger(s.y) && typeof s.off === "boolean" }
    Kept { id: file; name: "screen-setups"; onRead: j => { const v = JSON.parse(j); if (Array.isArray(v)) root.saved = v.filter(s => typeof s?.name === "string" && Array.isArray(s.screens) && s.screens.length && s.screens.every(root.ok) && s.screens.some(x => !x.off)).slice(0, 30) } }
    function keep(l) { saved = l; file.keep(l) }
    function add(name) { name = name.trim().slice(0, 40); if (name && now.some(s => !s.off)) keep([...saved.filter(s => s.name !== name), { name: name, screens: now.map(s => { const c = Object.assign({}, s); delete c.port; return c }) }]) }
    function like(s) { return s.screens.every(a => { const b = now.find(x => x.id === a.id); return b && b.off === a.off && (a.off || b.x === a.x && b.y === a.y && b.turn === a.turn && Math.abs(b.scale - a.scale) < 0.01 && b.mode === a.mode) }) }
    function use(s, quiet) {
        let lua = "";
        for (const a of s.screens) { const p = now.find(x => x.id === a.id)?.port; if (!p) { Action.show("monitor", "Those screens aren't here"); return }
            lua += a.off ? `hl.monitor({ output = "${p}", disabled = true }) ` : `hl.monitor({ output = "${p}", mode = "${a.mode}", position = "${a.x}x${a.y}", scale = ${a.scale}, transform = ${a.turn} }) `; }
        Quickshell.execDetached(["hyprctl", "eval", lua]); again.restart(); Action.show("monitor", s.name);
    }
    Process {
        id: look
        running: true; command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector { onStreamFinished: {
            try { root.now = JSON.parse(text).filter(m => /^[\w-]+$/.test(m.name)).map(m => ({ id: m.description || m.name, port: m.name, mode: `${m.width}x${m.height}@${Math.round(m.refreshRate * 100) / 100}`, scale: m.scale, turn: m.transform, x: m.x, y: m.y, off: m.disabled })) } catch (e) { return }
            if (root.changed) { root.changed = false; if (root.auto && root.fits.length && !root.fits.some(root.like)) root.use(root.fits[0], false) }
        } }
    }
    Timer { id: again; interval: 900; onTriggered: look.running = true }
    // a moment later: the screen settings do theirs first
    Timer { id: soon; interval: 1800; onTriggered: { root.changed = true; look.running = true } }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "monitoraddedv2" || e.name === "monitorremovedv2") { if (!again.running) soon.restart() } else if (e.name === "configreloaded") soon.restart() } }
    Connections { target: Extras; function onAct(id, what) { if (id !== "screensetups") return; const l = root.fits, i = l.findIndex(root.like); if (l.length) root.use(l[(i + 1) % l.length]); else Extras.open("screensetups") } }
    LazyLoader {
        active: Extras.windows.includes("screensetups")
        ExtraWindow {
            id: win
            extra: "screensetups"; title: "Screen setups"; implicitWidth: 640; implicitHeight: 540
            property string sure: ""
            Component.onCompleted: look.running = true
            // the screens as they stand, small
            component Map: Item {
                id: map
                property var screens: []
                readonly property var on: screens.filter(s => !s.off).map(s => { const [w, h] = s.mode.split("@")[0].split("x").map(Number), t = s.turn % 2; return { x: s.x, y: s.y, w: (t ? h : w) / s.scale, h: (t ? w : h) / s.scale, id: s.id } })
                readonly property real l: Math.min(...on.map(s => s.x))
                readonly property real t: Math.min(...on.map(s => s.y))
                readonly property real k: Math.min(width / (Math.max(...on.map(s => s.x + s.w)) - l), height / (Math.max(...on.map(s => s.y + s.h)) - t))
                Repeater { model: map.on; Rectangle { required property var modelData; x: (modelData.x - map.l) * map.k + 1; y: (modelData.y - map.t) * map.k + 1; width: modelData.w * map.k - 2; height: modelData.h * map.k - 2; radius: Theme.r(5); color: Theme.alpha(Theme.accent, 0.25); border.width: 1; border.color: Theme.accent } }
            }
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: "Screen setups"; about: "Put your screens right in Settings, Screens first. Then give it a name here" }
                RowLayout {
                    Layout.fillWidth: true; spacing: 14
                    Map { screens: root.now; implicitWidth: 120; implicitHeight: 64 }
                    Field { id: name; Layout.fillWidth: true; about: "Name for how it is now, like: Home"; input.maximumLength: 40; onEntered: save.clicked(); Component.onCompleted: input.forceActiveFocus() }
                    PillButton { id: save; icon: "add"; text: root.saved.some(s => s.name === name.text.trim()) ? "Change it" : "Save"; primary: true; enabled: name.text.trim() !== ""; onClicked: { if (enabled) root.add(name.text); name.text = "" } }
                }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                    model: root.saved
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool here: root.fits.some(s => s.name === modelData.name)
                        readonly property bool is: here && root.like(modelData)
                        width: ListView.view.width; height: 76; radius: Theme.r(16); color: Theme.surface; border.width: 1; border.color: is ? Theme.accent : Theme.alpha(Theme.text, 0.08)
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 12 } spacing: 14
                            Map { screens: row.modelData.screens; implicitWidth: 100; implicitHeight: 52; opacity: row.here ? 1 : 0.4 }
                            ColumnLayout { spacing: 1; Layout.fillWidth: true
                                Label { text: row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Label { text: row.is ? "Like this now" : row.here ? row.modelData.screens.length + (row.modelData.screens.length === 1 ? " screen" : " screens") : "Its screens aren't here"; color: Theme.subtext; font.pixelSize: Theme.px(11) } }
                            PillButton { visible: row.here && !row.is; text: "Use it"; primary: true; onClicked: root.use(row.modelData) }
                            PillButton { icon: "delete"; danger: win.sure === row.modelData.name; text: win.sure === row.modelData.name ? "Forget it?" : ""; onClicked: { if (win.sure !== row.modelData.name) win.sure = row.modelData.name; else root.keep(root.saved.filter(s => s.name !== row.modelData.name)) } }
                        }
                    }
                }
            }
        }
    }
}
