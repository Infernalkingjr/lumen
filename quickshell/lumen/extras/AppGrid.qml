import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

// Every app over the whole screen. Drop one on another and they're in a folder. Kept in ~/.config/lumen/app-grid.json
Scope {
    id: root
    property bool open: false
    property var folders: []         // [{ id, name, apps: [desktop ids] }]
    property bool loaded: false
    function clean(j) {
        const had = {};
        return (Array.isArray(j) ? j : []).filter(f => f && Array.isArray(f.apps)).slice(0, 60).map((f, i) => ({ id: i + 1, name: typeof f.name === "string" ? f.name.replace(/[\x00-\x1f]/g, "").slice(0, 40) : "", apps: f.apps.filter(a => typeof a === "string" && a.length < 200 && !had[a] && (had[a] = true)) })).filter(f => f.apps.length);
    }
    function keep(l) { folders = l.filter(f => f.apps.length); file.setText(JSON.stringify(folders.map(f => ({ name: f.name, apps: f.apps })), null, 2) + "\n") }
    function without(app) { return folders.map(f => ({ id: f.id, name: f.name, apps: f.apps.filter(a => a !== app) })) }
    function put(app, on) {          // on: a folder's number, or another app: a new folder with both
        if (app === on) return;
        const l = without(app), f = l.find(f => f.id === on);
        if (f) f.apps = [...f.apps, app]; else l.push({ id: Math.max(0, ...folders.map(f => f.id)) + 1, name: "Folder", apps: [on, app] });
        keep(l);
    }
    function out(app) { const l = without(app); keep(l) }
    FileView { id: file; path: Lumen.home + "/.config/lumen/app-grid.json"; printErrors: false; blockLoading: true; onLoadFailed: root.loaded = true; onLoaded: { try { root.folders = root.clean(JSON.parse(text())) } catch (e) {} root.loaded = true } }
    HotKey { extra: "appgrid"; name: "All apps"; onDown: { Lumen.close(); root.open = !root.open } }
    Connections { target: Action; function onAsked(what) { if (what === "grid") { Lumen.close(); root.open = !root.open } } }

    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: Theme.alpha(Theme.bg, 0.86)
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-island"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive     // that name gets the blur
            property int folder: 0           // the one that's open
            property int at: 0
            property string query: ""
            readonly property int cell: 148
            readonly property int cols: Math.max(3, Math.min(10, Math.floor((width - 160) / cell)))
            readonly property var all: AppLooks.list(DesktopEntries.applications.values.filter(e => !e.noDisplay)).sort((a, b) => a.name.localeCompare(b.name))
            readonly property var by: { const o = {}; for (const e of all) o[e.id] = e; return o }
            readonly property var inside: { const o = {}; for (const f of root.folders) for (const a of f.apps) o[a] = true; return o }
            // { key, folder } or { key, app }
            readonly property var items: {
                if (query) { const q = query.toLowerCase(), s = e => { const n = e.name.toLowerCase(); return n.startsWith(q) ? 3 : n.split(/\s+/).some(w => w.startsWith(q)) ? 2 : n.includes(q) ? 1 : (e.genericName + " " + (e.keywords || []).join(" ")).toLowerCase().includes(q) ? 0.5 : 0 }; return all.map(e => ({ e, s: s(e) })).filter(x => x.s).sort((a, b) => b.s - a.s).map(x => ({ key: x.e.id, app: x.e })) }
                return [...root.folders.filter(f => f.apps.some(a => by[a])).map(f => ({ key: "folder " + f.id, folder: f })), ...all.filter(e => !inside[e.id]).map(e => ({ key: e.id, app: e }))];
            }
            onQueryChanged: { at = 0; folder = 0 }
            function run(e) { root.open = false; Picks.run(e) }
            function pick(it) { if (!it) return; if (it.folder) folder = it.folder.id; else run(it.app) }
            function leave() { if (folder) folder = 0; else if (search.text) search.text = ""; else root.open = false }

            MouseArea { anchors.fill: parent; onClicked: win.folder ? win.folder = 0 : root.open = false }
            Rectangle {
                id: box
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 64 }
                width: 420; height: 46; radius: Theme.r(23); color: Theme.alpha(Theme.text, 0.08); opacity: win.folder ? 0.3 : 1
                Icon { id: glass; anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter } name: "search"; color: Theme.accent }
                TextInput {
                    id: search
                    anchors { left: glass.right; leftMargin: 10; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    focus: true; clip: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(16); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    Component.onCompleted: forceActiveFocus()
                    onTextChanged: win.query = text.trim()
                    Keys.onEscapePressed: win.leave()
                    Keys.onReturnPressed: win.pick(win.items[win.at])
                    Keys.onPressed: e => { const by = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -win.cols, [Qt.Key_Down]: win.cols, [Qt.Key_Tab]: 1 }[e.key]; if (by === undefined) return; const to = win.at + by; if (to >= 0 && to < win.items.length) win.at = to; e.accepted = true }
                    Label { visible: !search.text; anchors.fill: parent; text: "Search"; color: Theme.muted; font.pixelSize: Theme.px(16) }
                }
            }

            component AppCell: Item {
                id: cellItem
                property var app: null
                property var group: null         // a folder's
                property string key
                property bool lit: false
                signal pressed()
                width: win.cell; height: win.cell
                readonly property bool target: drag.on && drag.over === key
                Rectangle { anchors { fill: parent; margins: 5 } radius: Theme.r(24); color: cellItem.target ? Theme.alpha(Theme.accent, 0.35) : cellItem.lit || hov.hovered ? Theme.alpha(Theme.text, 0.09) : "transparent" }
                Item {
                    id: pic
                    width: 68; height: 68; anchors.horizontalCenter: parent.horizontalCenter; y: 20
                    scale: cellItem.target ? 0.85 : 1; opacity: drag.on && drag.key === cellItem.key ? 0.25 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }
                    IconImage { visible: cellItem.app !== null; anchors.centerIn: parent; implicitSize: 64; source: cellItem.app ? AppLooks.image(cellItem.app.icon) : ""; asynchronous: true }
                    Rectangle {
                        visible: cellItem.group !== null; anchors.fill: parent; radius: Theme.r(20); color: Theme.alpha(Theme.text, 0.12)
                        Grid { anchors.centerIn: parent; columns: 2; spacing: 5; Repeater { model: cellItem.group ? cellItem.group.apps.filter(a => win.by[a]).slice(0, 4) : []; IconImage { required property string modelData; implicitSize: 24; source: AppLooks.image(win.by[modelData].icon) } } }
                    }
                }
                Label { anchors { top: pic.bottom; topMargin: 8; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 } horizontalAlignment: Text.AlignHCenter; text: cellItem.app?.name ?? cellItem.group?.name ?? ""; font.pixelSize: Theme.px(12) }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: cellItem.pressed() }
                TapHandler { acceptedButtons: Qt.RightButton; enabled: cellItem.app !== null && AppLooks.on; onTapped: { const id = cellItem.app.id; root.open = false; AppLooks.open(id) } }
                DragHandler {
                    target: null; enabled: cellItem.app !== null && win.query === ""
                    onActiveChanged: if (active) { drag.app = cellItem.app; drag.key = cellItem.key; drag.on = true } else drag.drop()
                    onCentroidChanged: if (active) drag.move(centroid.scenePosition)
                }
            }
            // what's being carried
            Item {
                id: drag
                property bool on: false
                property var app: null
                property string key
                property string over: ""
                z: 10; visible: on; width: 64; height: 64
                IconImage { anchors.fill: parent; source: drag.app ? AppLooks.image(drag.app.icon) : "" }
                function move(p) {
                    x = p.x - 32; y = p.y - 32;
                    if (win.folder) { const q = card.mapFromItem(null, p.x, p.y); over = q.x < 0 || q.y < 0 || q.x > card.width || q.y > card.height ? "out" : ""; return }
                    const g = grid.contentItem.mapFromItem(null, p.x, p.y), i = Math.floor(g.y / win.cell) * win.cols + Math.floor(g.x / win.cell), it = g.x >= 0 && g.x < win.cols * win.cell && p.y > grid.y ? win.items[i] : null;
                    over = it && it.key !== key ? it.key : "";
                }
                function drop() {
                    if (!on) return; on = false;
                    if (win.folder) { if (over === "out") { const l = root.folders.find(f => f.id === win.folder); root.out(app.id); if (!l || l.apps.length < 2) win.folder = 0 } }
                    else if (over) root.put(app.id, over.startsWith("folder ") ? +over.slice(7) : over);
                    over = "";
                }
            }
            GridView {
                id: grid
                anchors { horizontalCenter: parent.horizontalCenter; top: box.bottom; topMargin: 34; bottom: parent.bottom; bottomMargin: 40 }
                width: win.cols * win.cell; cellWidth: win.cell; cellHeight: win.cell; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: !drag.on
                opacity: win.folder ? 0.25 : 1; enabled: !win.folder
                Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
                model: ScriptModel { values: win.items; objectProp: "key" }
                currentIndex: win.at
                delegate: AppCell { required property var modelData; required property int index; app: modelData.app ?? null; group: modelData.folder ?? null; key: modelData.key; lit: win.at === index && (win.query !== "" || win.at > 0); onPressed: win.pick(modelData) }
            }
            Label { visible: win.items.length === 0; anchors.centerIn: grid; text: "No app like that"; color: Theme.subtext }
            Rectangle {
                id: card
                readonly property var f: root.folders.find(f => f.id === win.folder) ?? null
                readonly property var apps: f ? f.apps.map(a => win.by[a]).filter(e => e) : []
                visible: f !== null
                anchors.centerIn: parent
                width: Math.min(5, Math.max(3, apps.length)) * win.cell + 40; height: Math.min(3, Math.ceil(apps.length / 5)) * win.cell + 96
                radius: Theme.r(34); color: Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
                scale: visible ? 1 : 0.85
                Behavior on scale { NumberAnimation { duration: Theme.ms(170); easing.type: Easing.OutBack } }
                MouseArea { anchors.fill: parent }
                TextInput {
                    id: name
                    anchors { top: parent.top; topMargin: 22; horizontalCenter: parent.horizontalCenter }
                    width: parent.width - 60; horizontalAlignment: TextInput.AlignHCenter; maximumLength: 40; selectByMouse: true
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(18); font.weight: Font.Bold; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    property int of: card.f?.id ?? 0
                    onOfChanged: if (of) text = card.f.name; else search.forceActiveFocus()
                    onTextEdited: root.keep(root.folders.map(f => f.id === win.folder ? { id: f.id, name: text, apps: f.apps } : f))
                    Keys.onReturnPressed: search.forceActiveFocus()
                    Keys.onEscapePressed: win.leave()
                }
                GridView {
                    anchors { top: name.bottom; topMargin: 14; horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
                    width: Math.min(5, Math.max(3, card.apps.length)) * win.cell; cellWidth: win.cell; cellHeight: win.cell; clip: !drag.on; interactive: !drag.on; boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel { values: card.apps.map(e => ({ key: e.id, app: e })); objectProp: "key" }
                    delegate: AppCell { required property var modelData; app: modelData.app; key: modelData.key; onPressed: win.run(app) }
                }
            }
            Label { visible: root.folders.length === 0 && !win.query; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 } text: "Drop an app on another to put them in a folder"; color: Theme.muted; font.pixelSize: Theme.px(12) }
        }
    }
}
