import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Flow: the side of Map that gets things done. A folder opens like a door, the ones you came through stay as spines on
// the left, a wheel of actions opens where you right-click, and the Pocket carries things from one place to another.
// Everything that changes a file is done by filed, which never overwrites and can undo.
FocusScope {
    id: flow
    required property var map                // for the reader
    property string roof: ""                // the folder that is the whole map
    readonly property var me: flow
    property string dir: ""
    property var room: null
    property var picked: ({})                // name → true, in this room
    readonly property var names: Object.keys(picked)
    property string cursor: ""
    property string anchorName: ""
    property string renaming: ""
    property string filter: ""
    property string sort: "name"
    property int zoom: 2                     // 0 lines, 1 to 3 bigger and bigger
    property bool hidden: false
    property var pocket: []                  // { path, kind, thumb, copy }
    property var seen: ({})                  // folder → what was in it, so going back is instant
    property var peeks: ({})
    property var thumbs: ({})
    property var texts: ({})
    property var weights: ({})
    property var places: []
    property var carried: []                 // what's being dragged
    property var ops: ({})
    property var clash: null
    property var wanted: null                // to pick once it shows up
    property bool nameIt: false
    property string toast: ""
    property bool canUndo: false
    property bool looking: false
    property int serial: 0
    signal toMap(string path)
    signal find()
    signal ai()
    readonly property bool bin: dir === "trash:"
    readonly property real spineW: 40

    function send(j) { map.ask(j) }
    function join(d, n) { return d === "/" ? "/" + n : d + "/" + n }
    function base(p) { return p === "trash:" ? "Trash" : p === roof && roof === Quickshell.env("HOME") ? "Home" : p.split("/").pop() || "Computer" }
    function parentOf(p) { const i = p.lastIndexOf("/"); return i <= 0 ? "/" : p.slice(0, i) }
    function pathOf(n) { return bin ? (room.where[n]?.[0] ?? "") : join(dir, n) }
    function uri(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function hue(p) { return p === roof || p === "/" || p === "trash:" ? Look.accent : Qt.color(Look.hues[map.hash(base(p)) % Look.hues.length]) }
    function size(s) { return s < 1000 ? s + " bytes" : s < 1e6 ? (s / 1e3).toFixed(0) + " KB" : s < 1e9 ? (s / 1e6).toFixed(1) + " MB" : (s / 1e9).toFixed(2) + " GB" }
    function when(mt) {
        if (!mt) return "";
        const d = new Date(mt * 1000), days = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(d).setHours(0, 0, 0, 0)) / 864e5);
        return days === 0 ? "Today " + Qt.formatTime(d, "HH:mm") : days === 1 ? "Yesterday" : days > 1 && days < 7 ? Qt.formatDate(d, "dddd") : Qt.formatDate(d, "d MMM yyyy");
    }
    function icon(k) { return ({ d: "folder", i: "image", v: "movie", a: "music_note", p: "picture_as_pdf", t: "description", j: "extension", z: "folder_zip", m: "deployed_code" })[k] ?? "draft" }
    function things(n) { return n === 1 ? "1 thing" : n + " things" }
    function note(text, undo) { toast = text; canUndo = undo === true; noteEnd.restart() }

    // ---------- going places ----------
    readonly property var way: {             // every folder above this one
        if (!dir || !roof) return [];
        if (bin) return [{ path: roof, name: base(roof) }];
        const out = []; let p = dir;
        while (p !== roof && p !== "/") { p = parentOf(p); out.unshift({ path: p, name: base(p) }) }
        return out;
    }
    function go(p, from, pick) {
        if (!p) return;
        if (p === dir) { if (pick) choose(pick); return }
        looking = false; renaming = ""; wheel.shut(); wanted = pick ? [pick] : null;
        const old = room, out = dir !== "" && (p === roof && bin || dir.startsWith(p === "/" ? "/" : p + "/"));
        if (old) { old.keep(); seen[dir].at = old.scroll }
        const went = dir; filter = ""; picked = {}; cursor = ""; anchorName = ""; dir = p;
        room = roomMade.createObject(rooms, { flow: flow, path: p, z: out ? 1 : 2 });
        if (out && !pick) cursor = base(went) === "Home" ? "" : went.slice(p === "/" ? 1 : p.length + 1).split("/")[0];
        if (old) { old.z = out ? 2 : 1; out ? old.leave(cursor) : old.fold() }
        room.enter(out, from ?? null);
        if (seen[p]) room.take(seen[p], true);
        send({ q: "ls", dir: p, hidden: hidden });
        if (enabled) forceActiveFocus();
    }
    function up() { if (bin) go(roof); else if (dir !== "/") go(parentOf(dir)) }
    function reveal(p) { if (p === roof || p === "/") go(p); else go(parentOf(p), null, base(p)) }
    function refresh() { send({ q: "ls", dir: dir, hidden: hidden }) }
    function start() { if (!dir && roof) { send({ q: "places" }); go(roof) } }
    onRoofChanged: start()

    // ---------- picking ----------
    function choose(n) { picked = n ? { [n]: true } : {}; cursor = n || ""; anchorName = cursor; if (n) room.see(n) }
    function toggle(n) { const p = Object.assign({}, picked); if (p[n]) delete p[n]; else p[n] = true; picked = p; cursor = n; anchorName = n }
    function stretch(n) {
        const l = room.names, a = Math.max(0, l.indexOf(anchorName)), b = l.indexOf(n), p = {};
        for (let i = Math.min(a, b); i <= Math.max(a, b); i++) p[l[i]] = true;
        picked = p; cursor = n; room.see(n);
    }
    function step(d, more) {
        const l = room.names; if (!l.length) return;
        const at = l.indexOf(cursor), i = at < 0 ? 0 : Math.max(0, Math.min(l.length - 1, at + d));
        if (more && at >= 0) stretch(l[i]); else choose(l[i]);
    }
    function chosen() { return names.length ? names : cursor ? [cursor] : [] }
    function open(n, card) {
        const d = room.info[n]; if (!d || bin) return;
        if (d.kind === "d") go(join(dir, n), card); else Quickshell.execDetached(["xdg-open", pathOf(n)]);
    }

    // ---------- doing ----------
    function run(what, args, bar) {
        const id = "f" + (++serial) + "-" + Date.now();
        send(Object.assign({ q: "do", id: id, what: what }, args)); return id;
    }
    function trash(ns) { if (ns.length && !bin) run("trash", { paths: ns.map(pathOf) }) }
    function putBack(ns) { if (ns.length) run("restore", { paths: ns.map(pathOf) }) }
    function rename(n, to) { renaming = ""; forceActiveFocus(); if (to.trim() && to !== n) run("rename", { paths: [pathOf(n)], name: to }) }
    function newFolder() { if (bin) return; nameIt = true; run("folder", { to: dir, name: "New folder" }) }
    function undo() { run("undo", {}) }
    function grab(ns, copy) {
        if (bin) return;
        const p = pocket.slice();
        for (const n of ns) {
            const path = pathOf(n), i = p.findIndex(x => x.path === path), d = room.info[n];
            if (i >= 0) p.splice(i, 1);
            const c = room.cardOf(n); if (c) flyer.createObject(flow, { from: c.mapToItem(flow, 0, 0, c.width, c.height), shot: thumbs[path] ?? "", tint: hue(path) });
            p.push({ path: path, kind: d?.kind ?? "o", thumb: thumbs[path] ?? "", copy: copy });
        }
        pocket = p; picked = {};
        clip.command = ["wl-copy", "--type", "text/uri-list"]; clip.running = false; clip.stdinEnabled = true; clip.running = true;
        clip.write(ns.map(n => uri(join(dir, n))).join("\r\n") + "\r\n"); clip.stdinEnabled = false;
    }
    function drop(to) {
        if (to === "trash:") { if (pocket.length) run("trash", { paths: pocket.map(p => p.path) }); pocket = []; return }
        if (!pocket.length) { paste.to = to; paste.running = true; return }
        for (const c of [false, true]) { const l = pocket.filter(p => p.copy === c).map(p => p.path); if (l.length) run(c ? "copy" : "move", { paths: l, to: to }) }
        pocket = [];
    }
    function dropped(e, to) {
        const mine = carried.length > 0;
        let l = mine ? carried.slice() : [];
        if (!mine) for (const u of e.urls) { const s = u.toString(); if (s.startsWith("file:///")) try { l.push(decodeURIComponent(s.slice(7))) } catch (x) {} }
        l = l.filter(p => p !== to);
        if (!l.length) return;
        e.accept(Qt.CopyAction);
        if (to === "trash:") { if (mine) run("trash", { paths: l }) }
        else run(mine ? "move" : "copy", { paths: l, to: to });
    }
    Process { id: clip }
    Process { id: paste; property string to; command: ["wl-paste", "-n", "-t", "text/uri-list"]
              stdout: StdioCollector { onStreamFinished: {
                  const l = []; for (const u of text.split(/\r?\n/)) if (u.startsWith("file:///")) try { l.push(decodeURIComponent(u.slice(7))) } catch (e) {}
                  if (l.length) flow.run("copy", { paths: l, to: paste.to }); else flow.note("Nothing to paste"); } } }
    function ask(p, k, mt) { if (thumbs[p] === undefined) { thumbs[p] = ""; send({ q: "thumb", path: p, kind: k, mt: mt }) } }

    signal gotThumb(string path)
    signal gotText(string path)
    signal gotPeek(string path)
    Connections { target: flow.map; function onRaw(j) { flow.heard(j) } }
    function heard(j) {
        if (j.r === "root") roof = j.dir;
        else if (j.r === "ls") {
            if (j.dir !== dir) return;
            if (j.error === "gone") { note("That folder isn't there any more"); go(dir.startsWith(roof + "/") ? parentOf(dir) : roof); return }
            const at = seen[dir]?.at ?? 0; seen[dir] = { rows: j.rows, places: j.places ?? {}, error: j.error, at: at };
            for (const r of j.rows) if (r[1] === "d") delete peeks[join(dir, r[0])];
            room.take(seen[dir], false);
        }
        else if (j.r === "places") places = j.list;
        else if (j.r === "thumb") { thumbs[j.path] = j.src; gotThumb(j.path) }
        else if (j.r === "text") { texts[j.path] = j.text; gotText(j.path) }
        else if (j.r === "peek") { peeks[j.dir] = j; gotPeek(j.dir) }
        else if (j.r === "weigh") { const w = Object.assign({}, weights); w[j.dir] = j; weights = w }
        else if (j.r === "clash") clash = j;
        else if (j.r === "op") {
            const o = Object.assign({}, ops);
            if (j.state === "run") { o[j.id] = j; ops = o; return }
            delete o[j.id]; ops = o;
            if (j.state === "done") {
                const mine = (j.paths ?? []).filter(p => parentOf(p) === dir).map(base);
                if (mine.length) wanted = mine;
                if (j.what === "folder" && nameIt) { nameIt = false; } else { if (nameIt) nameIt = false; if (!(j.what === "rename")) note(j.label, j.undo) }
                if (j.what === "folder" && mine.length) renameNext = mine[0];
            } else { nameIt = false; note(j.text, j.undo) }
            refresh();
        }
    }
    property string renameNext: ""
    function settled() {                     // new things are here: pick them
        if (!wanted) return;
        const l = wanted.filter(n => room.info[n] && room.names.indexOf(n) >= 0);
        if (!l.length) return;
        wanted = null; const p = {}; for (const n of l) p[n] = true; picked = p; cursor = l[0]; anchorName = l[0]; room.see(l[0]);
        if (renameNext === l[0]) { renameNext = ""; Qt.callLater(() => renaming = l[0]) }
    }

    function at() { const o = {}; for (const n of (room?.names ?? []).slice(0, 40)) { const c = room.cardOf(n); if (c) { const p = c.mapToItem(null, c.width / 2, c.height * 0.4); o[n] = [Math.round(p.x), Math.round(p.y)] } } return o }   // for tests

    // ---------- keys ----------
    Keys.onPressed: e => {
        e.accepted = true;
        const ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier, alt = e.modifiers & Qt.AltModifier, k = e.key, cols = room?.cols ?? 1;
        if (clash) { if (k === Qt.Key_Escape) clash = null; return }
        if (wheel.open) { if (k === Qt.Key_Escape) wheel.shut(); return }
        if (k === Qt.Key_Escape) { if (looking) looking = false; else if (filter) filter = ""; else if (names.length) picked = {}; else if (dir !== roof) up() }
        else if (k === Qt.Key_Space && !filter) { if (looking) looking = false; else if (cursor && !bin) looking = true }
        else if (k === Qt.Key_Left && alt || k === Qt.Key_Up && alt) up();
        else if (k === Qt.Key_Left) step(-1, shift); else if (k === Qt.Key_Right) step(1, shift);
        else if (k === Qt.Key_Up) step(-cols, shift); else if (k === Qt.Key_Down) step(cols, shift);
        else if (k === Qt.Key_Home && !ctrl) { if (room.names.length) choose(room.names[0]) }
        else if (k === Qt.Key_End) { if (room.names.length) choose(room.names[room.names.length - 1]) }
        else if (k === Qt.Key_PageUp) step(-cols * 4, shift); else if (k === Qt.Key_PageDown) step(cols * 4, shift);
        else if (ctrl && (k === Qt.Key_Return || k === Qt.Key_Enter)) flow.ai();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { const n = filter && !names.length ? room.names[0] : cursor; if (n) open(n, room.cardOf(n)) }
        else if (k === Qt.Key_Backspace) { if (filter) filter = filter.slice(0, -1); else up() }
        else if (k === Qt.Key_Delete) trash(chosen());
        else if (k === Qt.Key_F2) { if (cursor && !bin) { choose(cursor); renaming = cursor } }
        else if (k === Qt.Key_F5) refresh();
        else if (k === Qt.Key_Home && ctrl) go(roof);
        else if (ctrl && shift && k === Qt.Key_N) newFolder();
        else if (ctrl && k === Qt.Key_A) { const p = {}; for (const n of room.names) p[n] = true; picked = p }
        else if (ctrl && k === Qt.Key_Z) undo();
        else if (ctrl && k === Qt.Key_X) grab(chosen(), false);
        else if (ctrl && k === Qt.Key_C) grab(chosen(), true);
        else if (ctrl && k === Qt.Key_V) { if (!bin) drop(dir) }
        else if (ctrl && k === Qt.Key_H) { hidden = !hidden; refresh() }
        else if (ctrl && k === Qt.Key_F) flow.find();
        else if (ctrl && (k === Qt.Key_Equal || k === Qt.Key_Plus)) zoom = Math.min(3, zoom + 1);
        else if (ctrl && k === Qt.Key_Minus) zoom = Math.max(0, zoom - 1);
        else if (!ctrl && !alt && e.text.length && e.text.charCodeAt(0) >= 32 && k !== Qt.Key_Tab) filter += e.text;
        else e.accepted = false;
    }

    // ---------- the wheel ----------
    function choices() {
        const l = chosen(), one = l.length === 1 ? l[0] : "", d = one ? room.info[one] : null;
        if (bin) return l.length ? [{ i: "undo", t: "Put back", f: () => putBack(l) }] : [];
        if (!l.length) return [
            { i: "create_new_folder", t: "New folder", f: newFolder }, { i: "content_paste", t: pocket.length ? "Drop here" : "Paste", f: () => drop(dir) }, { i: "select_all", t: "Pick all", f: () => { const p = {}; for (const n of room.names) p[n] = true; picked = p } },
            { i: "terminal", t: "Open AI here", f: () => flow.ai() }, { i: "map", t: "Show on map", f: () => toMap(dir) }, { i: "undo", t: "Undo", f: undo }, { i: hidden ? "visibility_off" : "visibility", t: hidden ? "Hide hidden files" : "Hidden files", f: () => { hidden = !hidden; refresh() } }];
        const c = [];
        if (one) c.push({ i: "open_in_new", t: "Open", f: () => open(one, room.cardOf(one)) });
        if (one) c.push({ i: "visibility", t: "Look", f: () => { cursor = one; looking = true } });
        c.push({ i: "back_hand", t: "Take", f: () => grab(l, false) }, { i: "content_copy", t: "Copy", f: () => grab(l, true) }, { i: "delete", t: "To the Trash", f: () => trash(l) });
        c.push(d && (d.kind === "z" || /\.(jar|mrpack)$/i.test(one)) ? { i: "unarchive", t: "Unpack", f: () => run("unzip", { paths: [pathOf(one)] }) } : { i: "folder_zip", t: "Zip", f: () => run("zip", { paths: l.map(pathOf) }) });
        if (one) c.push({ i: "edit", t: "Rename", f: () => { choose(one); renaming = one } }, { i: "map", t: "Show on map", f: () => toMap(pathOf(one)) });
        return c;
    }
    function spin(item, x, y) { const p = item.mapToItem(flow, x, y), l = choices(); if (l.length) wheel.show(p.x, p.y, l) }

    // ---------- what you see ----------
    // places, across the top
    Row {
        id: bar
        anchors { left: parent.left; top: parent.top; margins: 14 }
        height: 38; spacing: 6
        Repeater {
            model: flow.places
            Rectangle {
                id: place
                required property var modelData
                readonly property bool here: flow.dir === modelData[1]
                readonly property bool slim: flow.width < 1180 && !here
                width: slim ? 38 : placeRow.implicitWidth + 26; height: 38; radius: 19
                color: placeDrop.containsDrag ? Look.accent : here ? Look.alpha(Look.accent, 0.22) : placeHover.hovered ? Look.alpha(Look.text, 0.12) : Look.alpha(Look.text, 0.055)
                Row { id: placeRow; anchors.centerIn: parent; spacing: 7
                      Icon { name: place.modelData[2]; size: 18; filled: place.here; color: placeDrop.containsDrag ? Look.accentFg : place.here ? Look.accent : Look.subtext; anchors.verticalCenter: parent.verticalCenter }
                      Text { visible: !place.slim; text: place.modelData[0]; textFormat: Text.PlainText; color: placeDrop.containsDrag ? Look.accentFg : Look.text; anchors.verticalCenter: parent.verticalCenter; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } } }
                HoverHandler { id: placeHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: flow.go(place.modelData[1]) }
                DropArea { id: placeDrop; anchors.fill: parent; onDropped: e => flow.dropped(e, place.modelData[1]) }
            }
        }
    }

    // the folders you came through
    Row {
        id: spines
        anchors { left: parent.left; top: bar.bottom; bottom: parent.bottom; margins: 14; topMargin: 12 }
        spacing: 6
        readonly property real wide: flow.way.reduce((s, w, i) => s + spines.widthOf(i) + 6, 0)
        function widthOf(i) { return flow.way.length > 6 && i > 0 && i < flow.way.length - 4 ? 14 : flow.spineW }
        Repeater {
            model: flow.way
            Rectangle {
                id: spine
                required property var modelData
                required property int index
                readonly property color hue: flow.hue(modelData.path)
                readonly property bool slim: width < 30
                width: spines.widthOf(index); height: spines.height; radius: Math.min(16, width / 2)
                color: Look.mix(Look.surface, hue, spineDrop.containsDrag ? 0.75 : spineHover.hovered ? 0.42 : 0.24)
                Behavior on color { ColorAnimation { duration: 120 } }
                Text {
                    visible: !spine.slim; anchors.centerIn: parent; rotation: -90; width: Math.min(implicitWidth, spine.height - 40); elide: Text.ElideMiddle
                    text: spine.modelData.name; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold }
                }
                HoverHandler { id: spineHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: flow.go(spine.modelData.path) }
                DropArea { id: spineDrop; anchors.fill: parent; onDropped: e => flow.dropped(e, spine.modelData.path) }
                Timer { interval: 900; running: spineDrop.containsDrag; onTriggered: flow.go(spine.modelData.path) }
            }
        }
    }

    Item {
        id: rooms
        anchors { left: parent.left; right: parent.right; top: bar.bottom; bottom: parent.bottom; margins: 14; topMargin: 12; leftMargin: 14 + spines.wide }
    }
    Component { id: roomMade; Room {} }

    // one look at a file
    Glance { id: glance; flow: me; anchors.fill: rooms; z: 20 }

    // what's being typed
    Rectangle {
        visible: flow.filter !== ""; z: 22
        anchors { horizontalCenter: rooms.horizontalCenter; top: rooms.top; topMargin: 18 }
        height: 44; width: typed.implicitWidth + 44; radius: 22; color: Look.accent
        Text { id: typed; anchors.centerIn: parent; text: flow.filter + (flow.room?.names.length ? "" : "   nothing here"); textFormat: Text.PlainText; color: Look.accentFg; font { family: Look.font; pixelSize: 17; weight: Font.DemiBold } }
    }

    // the Pocket
    Rectangle {
        id: tray
        readonly property bool on: flow.pocket.length > 0 || trayDrop.containsDrag || (flow.carried.length > 0)
        z: 25; anchors.horizontalCenter: rooms.horizontalCenter
        y: on ? parent.height - height - 28 : parent.height + 10
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
        visible: y < parent.height
        width: trayRow.implicitWidth + 28; height: 68; radius: 28
        color: trayDrop.containsDrag ? Look.mix(Look.surface2, Look.accent, 0.4) : Look.surface2; border.width: 1; border.color: Look.alpha(Look.text, 0.16)
        MouseArea { anchors.fill: parent }
        DropArea { id: trayDrop; anchors.fill: parent; onDropped: e => { if (flow.carried.length) { flow.grab(flow.carried.map(p => p.slice(flow.dir === "/" ? 1 : flow.dir.length + 1)), false); e.accept(Qt.CopyAction) } } }
        Row {
            id: trayRow
            anchors.centerIn: parent; spacing: 12
            Row {
                spacing: -14; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: flow.pocket.slice(-7)
                    Rectangle {
                        id: held
                        required property var modelData
                        width: 62; height: 42; radius: 10; color: Look.mix(Look.surface, flow.hue(modelData.path), 0.4); border.width: 2; border.color: Look.surface2; y: heldHover.hovered ? -8 : 0
                        Behavior on y { NumberAnimation { duration: 120 } }
                        Icon { anchors.centerIn: parent; name: flow.icon(held.modelData.kind); size: 22; filled: true; color: Look.mix(Look.surface, flow.hue(held.modelData.path), 0.9) }
                        Image { anchors { fill: parent; margins: 2 } source: held.modelData.thumb ? "file://" + held.modelData.thumb : ""; sourceSize.width: 120; asynchronous: true; mipmap: true }
                        HoverHandler { id: heldHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: flow.pocket = flow.pocket.filter(p => p.path !== held.modelData.path) }
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { text: !flow.pocket.length ? "Pocket" : flow.pocket.length === 1 ? flow.base(flow.pocket[0].path) : flow.things(flow.pocket.length); textFormat: Text.PlainText; width: Math.min(implicitWidth, 220); elide: Text.ElideMiddle; color: Look.text; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold } }
                Text { readonly property int c: flow.pocket.filter(p => p.copy).length; text: !flow.pocket.length ? "Drop here to carry it" : c === 0 ? "Will be moved" : c === flow.pocket.length ? "Will be copied" : c + " copied, the rest moved"; color: Look.subtext; font { family: Look.font; pixelSize: 12 } }
            }
            Rectangle {
                visible: flow.pocket.length > 0; anchors.verticalCenter: parent.verticalCenter; width: dropText.implicitWidth + 32; height: 40; radius: 20; color: flow.bin ? Look.alpha(Look.text, 0.1) : Look.accent; opacity: dropHover.hovered ? 0.88 : 1
                Text { id: dropText; anchors.centerIn: parent; text: "Drop here"; color: flow.bin ? Look.muted : Look.accentFg; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold } }
                HoverHandler { id: dropHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !flow.bin; onTapped: flow.drop(flow.dir) }
            }
            Icon { visible: flow.pocket.length > 0; anchors.verticalCenter: parent.verticalCenter; name: "close"; size: 20; color: Look.subtext; TapHandler { margin: 10; onTapped: flow.pocket = [] } }
        }
    }
    Component {
        id: flyer
        Rectangle {
            id: ghost
            property rect from
            property string shot
            property color tint
            property real t: 0
            z: 30; radius: 12; color: Look.mix(Look.surface, tint, 0.5)
            x: from.x + (flow.width / 2 - 30 - from.x) * t; y: from.y + (flow.height - 90 - from.y) * t - Math.sin(t * Math.PI) * 60
            width: from.width + (62 - from.width) * t; height: from.height * 0.75 + (42 - from.height * 0.75) * t; opacity: 1 - t * t * 0.6
            Image { anchors.fill: parent; source: ghost.shot ? "file://" + ghost.shot : "" }
            NumberAnimation on t { from: 0; to: 1; duration: 340; easing.type: Easing.InOutCubic; onFinished: ghost.destroy() }
        }
    }

    // how it's going, and what just happened
    Column {
        z: 26; anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
        spacing: 8
        Repeater {
            model: Object.keys(flow.ops)
            Rectangle {
                id: op
                required property string modelData
                readonly property var o: flow.ops[modelData] ?? null
                width: 330; height: 62; radius: 22; color: Look.surface2; border.width: 1; border.color: Look.alpha(Look.text, 0.16)
                Text { x: 18; y: 12; width: 250; elide: Text.ElideMiddle; text: op.o?.label ?? ""; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } }
                Rectangle { x: 18; y: 40; width: 250; height: 6; radius: 3; color: Look.alpha(Look.text, 0.12)
                            Rectangle { height: 6; radius: 3; color: Look.accent; width: op.o?.total > 0 ? Math.max(6, parent.width * Math.min(1, op.o.done / op.o.total)) : 6 } }
                Icon { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } name: "close"; size: 20; color: Look.subtext; TapHandler { margin: 10; onTapped: flow.send({ q: "stop", id: op.modelData }) } }
            }
        }
        Rectangle {
            anchors.right: parent.right; visible: opacity > 0; opacity: flow.toast !== "" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            width: said.implicitWidth + 36; height: 44; radius: 22; color: Look.surface2; border.width: 1; border.color: Look.alpha(Look.text, 0.16)
            Row { id: said; anchors.centerIn: parent; spacing: 14
                  Text { id: saidText; text: flow.toast; textFormat: Text.PlainText; width: Math.min(implicitWidth, 380); elide: Text.ElideMiddle; color: Look.text; font { family: Look.font; pixelSize: 13 } }
                  Text { visible: flow.canUndo; text: "Undo"; color: Look.accent; font { family: Look.font; pixelSize: 13; weight: Font.Bold }
                         HoverHandler { cursorShape: Qt.PointingHandCursor } TapHandler { margin: 10; onTapped: { flow.toast = ""; flow.undo() } } } }
        }
    }
    Timer { id: noteEnd; interval: 6000; onTriggered: flow.toast = "" }

    // the same name is already there
    Rectangle {
        anchors.fill: parent; z: 40; visible: flow.clash !== null; color: Look.alpha(Look.bg, 0.6)
        MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: e => e.accepted = true; onClicked: flow.clash = null }
        Rectangle {
            anchors.centerIn: parent; width: 460; height: askCol.implicitHeight + 44; radius: 28; color: Look.surface; border.width: 1; border.color: Look.alpha(Look.text, 0.16)
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                id: askCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
                spacing: 8
                readonly property var l: flow.clash?.names ?? []
                Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: askCol.l.length === 1 ? askCol.l[0] + " is already there" : askCol.l.length + " of these are already there"; textFormat: Text.PlainText; color: Look.text; font { family: Look.font; pixelSize: 18; weight: Font.DemiBold } }
                Text { Layout.fillWidth: true; Layout.bottomMargin: 8; visible: askCol.l.length > 1; elide: Text.ElideRight; text: askCol.l.slice(0, 4).join(", "); textFormat: Text.PlainText; color: Look.subtext; font { family: Look.font; pixelSize: 13 } }
                Repeater {
                    model: [["both", "Keep both", "The new one gets a number"], ["replace", "Replace", "The old one goes to the Trash"], ["skip", "Leave those out", "Only bring the others"]]
                    Rectangle {
                        id: way_
                        required property var modelData
                        required property int index
                        visible: modelData[0] !== "skip" || (flow.clash?.job.paths.length ?? 0) > askCol.l.length
                        Layout.fillWidth: true; Layout.preferredHeight: 54; radius: 20; color: Look.alpha(index === 0 ? Look.accent : Look.text, wayHover.hovered ? 0.3 : index === 0 ? 0.2 : 0.07)
                        Text { x: 18; y: 9; text: way_.modelData[1]; color: Look.text; font { family: Look.font; pixelSize: 14; weight: Font.DemiBold } }
                        Text { x: 18; y: 29; text: way_.modelData[2]; color: Look.subtext; font { family: Look.font; pixelSize: 12 } }
                        HoverHandler { id: wayHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { const j = flow.clash.job; flow.clash = null; flow.run(j.what, { paths: j.paths, to: j.to, clash: way_.modelData[0] }) } }
                    }
                }
                Text { Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6; text: "Don't do it"; color: Look.subtext; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold } HoverHandler { cursorShape: Qt.PointingHandCursor } TapHandler { margin: 10; onTapped: flow.clash = null } }
            }
        }
    }

    Wheel { id: wheel; anchors.fill: parent; z: 35; onShutDown: if (flow.enabled && flow.renaming === "") flow.forceActiveFocus() }
    property alias ring: wheel

    // dragging, also to other apps. They only ever get a copy
    Item {
        id: carrier
        Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.proposedAction: Qt.CopyAction
        Drag.hotSpot: Qt.point(20, 20)
        Drag.onDragFinished: { Drag.active = false; flow.carried = [] }
    }
    function carry(card, n) {
        if (bin || carried.length) return;
        if (!picked[n]) choose(n);
        const l = names.map(pathOf);
        card.grabToImage(r => {
            carrier.Drag.imageSource = r.url; carrier.Drag.mimeData = { "text/uri-list": l.map(uri).join("\r\n") + "\r\n" };
            carried = l; carrier.Drag.active = true;   // it starts a moment later, and is over when Drag says so
        }, Qt.size(card.width * 0.6, card.height * 0.6));
    }
}
