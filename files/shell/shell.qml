//@ pragma AppId lumen-map
//@ pragma IconTheme Papirus-Dark
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Your folders, two ways: Flow, where you get things done, and Map, one place you can fly around in.
ShellRoot {
    FloatingWindow {
        id: win
        title: "Files"
        implicitWidth: 1500; implicitHeight: 900
        color: Look.alpha(Look.bg, Look.dark ? 0.82 : 0.9)
        onClosed: Qt.quit()

        // two sides of the same folders: Flow to get things done, the map to see it all. Ctrl+M goes between
        property bool mapping: Quickshell.env("MAP_MODE") ? Quickshell.env("MAP_MODE") === "map" : !/filed$/.test(Quickshell.env("MAP_READER"))
        function about(n) {
            if (!n) return "";
            const s = n.size, size = n.kind === "d" ? Number(Math.max(0, n.count)).toLocaleString(Qt.locale("en_US"), "f", 0) + (n.count === 1 ? " thing" : " things")
                : s < 1000 ? s + " bytes" : s < 1e6 ? (s / 1e3).toFixed(0) + " KB" : s < 1e9 ? (s / 1e6).toFixed(1) + " MB" : (s / 1e9).toFixed(2) + " GB";
            const d = new Date(n.mt * 1000), days = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(d).setHours(0, 0, 0, 0)) / 864e5);
            return size + (n.mt > 0 ? "   " + (days === 0 ? "Today " + Qt.formatTime(d, "HH:mm") : days === 1 ? "Yesterday" : days > 1 && days < 7 ? Qt.formatDate(d, "dddd") : Qt.formatDate(d, "d MMM yyyy")) : "");
        }
        function focusBack() { mapping ? world.forceActiveFocus() : flow.forceActiveFocus() }
        function toMap(p) { mapping = true; if (p && p !== "trash:" && p !== world.root.path && p.startsWith(world.root.path + "/")) { const i = p.lastIndexOf("/"); world.goPath(p.slice(0, i), p.slice(i + 1)) } else world.go(world.root); focusBack() }
        function toFlow() { if (ask.open) ask.shut(); if (time.open) time.toggle(); mapping = false; const h = world.here() ?? world.root, s = world.sel; if (s && s.parent && (s.kind !== "d" || s.parent === h)) flow.reveal(s.path); else flow.go(h.kind === "d" ? h.path : h.parent.path); focusBack() }
        function flip() { if (mapping) toFlow(); else toMap(flow.names.length === 1 ? flow.pathOf(flow.names[0]) : flow.dir) }
        Shortcut { sequence: "Ctrl+M"; onActivated: win.flip() }
        Shortcut { sequences: ["Ctrl+Q", "Ctrl+W"]; onActivated: Qt.quit() }

        Item {
        id: mapSide
        anchors.fill: parent; visible: opacity > 0; opacity: win.mapping ? 1 : 0; scale: win.mapping ? 1 : 1.06; enabled: win.mapping
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        World {
            id: world
            crumbs: spot.width + 14
            anchors.fill: parent
            onFound: (text, hits) => { if (text === box.text.trim()) { list.hits = hits; list.at = 0; list.done = text } }
            Component.onCompleted: if (win.mapping) forceActiveFocus()
            Keys.onPressed: e => {
                e.accepted = true;
                const ctrl = e.modifiers & Qt.ControlModifier;
                if (e.key === Qt.Key_Tab) { if (time.open) time.toggle(); ask.show() }
                else if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) ask.terminal();
                else if (ask.open && e.key === Qt.Key_Escape) ask.shut();
                else if (time.open && !ctrl && (e.key === Qt.Key_Left || e.key === Qt.Key_Right) && !(e.modifiers & Qt.AltModifier)) world.day(Math.max(0, Math.min(time.count - 1, world.ago + (e.key === Qt.Key_Left ? 1 : -1))));
                else if (time.open && e.key === Qt.Key_Escape) time.toggle();
                else if (ctrl && e.key === Qt.Key_T) { if (ask.open) ask.shut(); time.toggle() }
                else if (e.key === Qt.Key_Left && (e.modifiers & Qt.AltModifier)) back();
                else if (e.key === Qt.Key_Left) move(-1, 0); else if (e.key === Qt.Key_Right) move(1, 0);
                else if (e.key === Qt.Key_Up) move(0, -1); else if (e.key === Qt.Key_Down) move(0, 1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) enter();
                else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Backspace) up();
                else if (e.key === Qt.Key_Home) go(root);
                else if (ctrl && e.key === Qt.Key_H) setHidden(!hidden);
                else if (ctrl && (e.key === Qt.Key_Q || e.key === Qt.Key_W)) Qt.quit();
                else if (ctrl && (e.key === Qt.Key_Equal || e.key === Qt.Key_Plus)) { zp = Qt.point(width / 2, height / 2); zq += 0.6 }
                else if (ctrl && e.key === Qt.Key_Minus) { zp = Qt.point(width / 2, height / 2); zq -= 0.6 }
                else if (ctrl && e.key === Qt.Key_F) box.forceActiveFocus();
                else if (!ctrl && e.text.length && e.text.charCodeAt(0) > 32) { box.text = e.text; box.forceActiveFocus() }
                else e.accepted = false;
            }
        }

        // where you are
        Rectangle {
            id: spot
            anchors { left: parent.left; top: parent.top; margins: 14 }
            height: 36; radius: 18; width: crumbs.implicitWidth + 24
            color: Look.alpha(Look.bg, 0.86); border.width: 1; border.color: Look.alpha(Look.text, 0.1)
            Row {
                id: crumbs
                anchors.centerIn: parent; spacing: 2
                Repeater {
                    // names and paths only: a Repeater copies all it's given, and a folder leads to the whole map
                    model: { const w = world.where.map(n => ({ name: n.name, path: n.path })); return w.length > 6 ? [w[0], { name: "…", path: "" }, ...w.slice(-4)] : w }
                    Row {
                        id: c
                        required property var modelData
                        required property int index
                        spacing: 2
                        Icon { visible: c.index > 0; name: "chevron_right"; size: 16; color: Look.muted; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle {
                            width: Math.min(220, t.implicitWidth + 12); height: 26; radius: 13; color: h.hovered && c.modelData.path ? Look.alpha(Look.text, 0.1) : "transparent"
                            Text { id: t; anchors { fill: parent; leftMargin: 6; rightMargin: 6 } verticalAlignment: Text.AlignVCenter; text: c.modelData.name; textFormat: Text.PlainText; elide: Text.ElideMiddle
                                   color: c.index === crumbs.children.length - 2 ? Look.text : Look.subtext; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } }
                            HoverHandler { id: h; cursorShape: c.modelData.path ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler { onTapped: { const w = world.where.find(n => n.path === c.modelData.path); if (w) world.go(w) } }
                        }
                    }
                }
            }
        }

        // what's picked
        Rectangle {
            readonly property var n: world.focusNode
            visible: n !== null && n !== world.root && !finder.visible && !time.open && !ask.open && world.status === ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            height: 38; radius: 19; width: info.implicitWidth + 32
            color: Look.alpha(Look.bg, 0.88); border.width: 1; border.color: Look.alpha(Look.text, 0.1)
            Row {
                id: info
                anchors.centerIn: parent; spacing: 12
                Text { text: parent.parent.n?.name ?? ""; textFormat: Text.PlainText; width: Math.min(implicitWidth, 420); elide: Text.ElideMiddle; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } }
                Text { text: win.about(parent.parent.n); color: Look.subtext; font { family: Look.font; pixelSize: 13 } }
            }
        }
        Text {
            visible: text !== ""; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
            text: world.status; color: Look.subtext; font { family: Look.font; pixelSize: 14 }
        }

        // the keys, until the first move
        Rectangle {
            id: keysPill
            visible: world.ready && world.trail.length === 0 && !finder.visible
            anchors { right: parent.right; top: parent.top; margins: 14 }
            height: 36; radius: 18; width: keys.implicitWidth + 28; color: Look.alpha(Look.bg, 0.86); border.width: 1; border.color: Look.alpha(Look.text, 0.1)
            Text { id: keys; anchors.centerIn: parent; text: "Type to fly somewhere    Tab to ask    Click to go in    Right click to go out"; color: Look.subtext; font { family: Look.font; pixelSize: 13 } }
        }

        Ask {
            id: ask
            map: world
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            width: Math.min(parent.width - 140, 680)
        }
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: 14; rightMargin: 60 }
            width: 38; height: 38; radius: 19; visible: !time.open || parent.width > 1260
            color: ask.open ? Look.accent : Look.alpha(Look.bg, 0.88); border.width: ask.open ? 0 : 1; border.color: Look.alpha(Look.text, askHover.hovered ? 0.35 : 0.1)
            Icon { anchors.centerIn: parent; name: "forum"; size: 19; color: ask.open ? Look.accentFg : Look.text }
            HoverHandler { id: askHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: if (ask.open) ask.shut(); else { if (time.open) time.toggle(); ask.show() } }
        }

        // back in time
        Timeline {
            id: time
            map: world
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            width: Math.min(parent.width - 140, 980)
        }
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: 14 }
            width: 38; height: 38; radius: 19
            color: time.open ? Look.accent : Look.alpha(Look.bg, 0.88); border.width: time.open ? 0 : 1; border.color: Look.alpha(Look.text, clockHover.hovered ? 0.35 : 0.1)
            Icon { anchors.centerIn: parent; name: "history"; size: 20; color: time.open ? Look.accentFg : Look.text }
            HoverHandler { id: clockHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { if (ask.open) ask.shut(); time.toggle(); world.forceActiveFocus() } }
        }

        }

        Desk {
            id: flow
            map: world
            anchors.fill: parent; visible: opacity > 0; opacity: win.mapping ? 0 : 1; scale: win.mapping ? 0.94 : 1; enabled: !win.mapping
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            onToMap: p => win.toMap(p)
            onFind: box.forceActiveFocus()
            onAi: { const n = names.length === 1 && room.info[names[0]]?.kind === "d" ? pathOf(names[0]) : dir; if (bin) return; note(ask.terminalIn(n) ? "Opening " + ask.ai.name + " in " + base(n) : "No AI found") }
            Keys.onTabPressed: { win.toMap(dir); ask.show() }
            Component.onCompleted: if (!win.mapping) forceActiveFocus()
        }
        Rectangle {   // which side
            z: 30; anchors { right: parent.right; top: parent.top; margins: 14 }
            width: 38; height: 38; radius: 19; visible: !keysPill.visible || !win.mapping
            color: flipHover.hovered ? Look.accent : Look.alpha(win.mapping ? Look.bg : Look.text, win.mapping ? 0.88 : 0.07)
            Icon { anchors.centerIn: parent; name: win.mapping ? "folder_open" : "map"; size: 20; color: flipHover.hovered ? Look.accentFg : Look.text }
            HoverHandler { id: flipHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: win.flip() }
        }

        // flying by name
        Rectangle {
            id: finder
            z: 50
            visible: box.text !== "" || box.activeFocus
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 64 }
            width: 560; height: 54 + (list.hits.length ? list.hits.length * 46 + 10 : 0); radius: 26
            color: Look.alpha(Look.bg, 0.95); border.width: 1; border.color: Look.alpha(Look.text, 0.14)
            function shut() { box.text = ""; list.hits = []; win.focusBack() }
            RowLayout {
                id: field
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 20; rightMargin: 20 }
                height: 54; spacing: 12
                Icon { name: win.mapping ? "flight" : "search"; size: 21; color: Look.accent }
                TextInput {
                    id: box
                    Layout.fillWidth: true
                    color: Look.text; font { family: Look.font; pixelSize: 17 } clip: true
                    selectionColor: Look.accent; selectedTextColor: Look.accentFg
                    onTextChanged: { const t = text.trim(); if (t) world.ask({ q: "find", s: t }); else list.hits = [] }
                    Keys.onEscapePressed: finder.shut()
                    Keys.onDownPressed: list.at = Math.min(list.at + 1, list.hits.length - 1)
                    Keys.onUpPressed: list.at = Math.max(0, list.at - 1)
                    Keys.onReturnPressed: list.fly(list.at)
                    Keys.onPressed: e => { if (e.key === Qt.Key_Backspace && text === "") { finder.shut(); e.accepted = true } }
                    Text { visible: !box.text; anchors.verticalCenter: parent.verticalCenter; text: win.mapping ? "Where to?" : "Find anything"; color: Look.muted; font: box.font }
                }
                Text { visible: box.text.trim() !== "" && list.done === box.text.trim() && !list.hits.length; text: "Nothing called that"; color: Look.muted; font { family: Look.font; pixelSize: 13 } }
            }
            Column {
                id: list
                property var hits: []
                property int at: 0
                property string done
                function fly(i) { const h = hits[i]; if (!h || done !== box.text.trim()) return; finder.shut(); win.mapping ? world.goPath(h.dir, h.name) : flow.reveal(h.dir + "/" + h.name) }
                anchors { left: parent.left; right: parent.right; top: field.bottom; margins: 8; topMargin: 0 }
                Repeater {
                    model: list.hits
                    Rectangle {
                        id: hit
                        required property var modelData
                        required property int index
                        width: list.width; height: 46; radius: 18; color: index === list.at ? Look.alpha(Look.accent, 0.18) : "transparent"
                        Icon { id: hi; x: 14; anchors.verticalCenter: parent.verticalCenter; size: 20; color: Look.accent; name: ({ d: "folder", i: "image", v: "movie", a: "music_note", p: "picture_as_pdf", t: "description", j: "extension", z: "folder_zip" })[hit.modelData.kind] ?? "draft" }
                        Column {
                            anchors { left: hi.right; right: parent.right; leftMargin: 12; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            Text { width: parent.width; elide: Text.ElideMiddle; text: hit.modelData.name; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 14; weight: hit.index === list.at ? Font.DemiBold : Font.Normal } }
                            Text { width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText; text: "Home" + hit.modelData.dir.slice(world.root.path.length).replace(/\//g, " › "); color: Look.subtext; font { family: Look.font; pixelSize: 11 } }
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: list.at = hit.index; onClicked: list.fly(hit.index); cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "map"
        function fly(path: string): void { const dir = path.length > 1 && path.endsWith("/"); if (dir) path = path.slice(0, -1); if (!win.mapping) { dir ? flow.go(path) : flow.reveal(path); return } const i = path.lastIndexOf("/"); world.goPath(path.slice(0, i), path.slice(i + 1)) }
        function state(): string { return JSON.stringify({ here: world.here()?.path, sel: world.sel?.path ?? "", flying: world.flying, shown: world.shownCount, folders: Object.keys(world.by).length, worst: Math.round(world.worst * 1000), trail: world.trail.length, slowest: world.slowest, frames: world.frames, kept: world.kept, late: world.late, near: world.near(world.sel), playing: world.playing, ago: world.ago, lit: Object.keys(world.lit).length, top: world.busy.map(t => t.name + " " + t.n), bars: world.bars.length, aw: world.aw, hits: list.hits.length }) }
        function calm(): void { world.worst = 0; world.slowest = 0; world.late = []; world.frames = 0 }
        function day(ago: int): void { if (!time.open) time.toggle(); world.day(ago) }
        function ask(q: string): void { ask.show(); ask.send(q) }
        function ai(): string { return JSON.stringify({ open: ask.open, use: ask.use, ais: ask.ais.map(x => x.id), busy: ask.busy, said: ask.said, wrong: ask.wrong, step: ask.step, session: ask.session, marks: Object.keys(world.marks ?? {}), spark: world.spark }) }
        function time(): void { time.toggle() }
        function flip(): void { win.flip() }
        function flow_(): string { return JSON.stringify({ map: win.mapping, dir: flow.dir, names: flow.room?.names.slice(0, 40), n: flow.room?.names.length, picked: flow.names, cursor: flow.cursor, pocket: flow.pocket.map(p => p.path), toast: flow.toast, clash: flow.clash?.names ?? null, looking: flow.looking, renaming: flow.renaming, filter: flow.filter, wheel: flow.ring.open ? flow.ring.list.map(x => x.t) : null, ops: Object.keys(flow.ops).length, cards: flow.at() }) }
        function home(): void { world.go(world.root) }
        function up(): void { world.up() }
    }
}
