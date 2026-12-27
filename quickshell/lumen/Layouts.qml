pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "LayoutRules.js" as Rules

// Saved arrangements of the widgets, in ~/.config/lumen/layouts.json. Switching first keeps the
// arrangement you had if no layout has it, and the last change can always be undone.
Singleton {
    id: root
    property var list: []            // [{ name, saved, screen, widgets, mailNames, kept }]
    property bool loaded: false
    property string bad: ""          // the text of a file that can't be read: put aside before it's written over
    property var undoing: null       // { text, list, desk }: before the last change. desk is only there after a switch
    readonly property string badNote: bad ? "layouts.json can't be read. It's put aside when you save a layout" : ""
    readonly property int most: Rules.LONGEST

    signal measure()                 // DesktopWidgets answers with sizes and screen, right away
    property var sizes: ({})         // widget id → [x, y, width, height]
    property var screen: [1920, 1080]

    // ---------- what the desktop looks like now ----------
    readonly property var ids: Desktop.builtin.map(w => w.id).concat(Object.keys(Desktop.places).filter(id => id.startsWith("app:")))
    readonly property var now: {
        const p = {};
        for (const id of ids) {
            const w = Desktop.places[id] ?? {};
            p[id] = { on: Desktop.isOn(id) };
            if (!id.startsWith("app:")) p[id].look = Desktop.look(id);
            if (w.x !== undefined) { p[id].x = w.x; p[id].y = w.y }
        }
        return p;
    }
    // what a layout means here. Widgets it doesn't know are newer than it: off, but an app's stay as they are
    function target(l) {
        const p = Rules.fit(l, screen), out = {};
        for (const id of ids) {
            if (p[id]) out[id] = Object.assign(id.startsWith("app:") ? {} : { look: Desktop.look(id) }, p[id]);
            else out[id] = id.startsWith("app:") ? now[id] : Object.assign({}, now[id], { on: false });
        }
        for (const id in p) if (id.startsWith("app:") && !out[id]) out[id] = p[id];   // its app isn't running yet
        return out;
    }
    function isNow(l) {
        return Rules.same(target(l), now, ids) && (l.mailNames === undefined || !(now.mail.on || now.calls.on) || l.mailNames === Desktop.mailNames);
    }
    readonly property string current: Desktop.loaded ? list.find(l => isNow(l))?.name ?? "" : ""

    function shot(name, kept) {
        sizes = {};
        if (Quickshell.screens.length) screen = [Quickshell.screens[0].width, Quickshell.screens[0].height];
        measure();
        const p = {};
        for (const id in now) {
            p[id] = Object.assign({}, now[id]);
            const s = sizes[id];
            if (s) { p[id].size = [s[2], s[3]]; if (p[id].x === undefined) p[id].at = [s[0], s[1]] }
        }
        return Rules.layout({ name: name, saved: Qt.formatDateTime(new Date(), "yyyy-MM-ddTHH:mm"), screen: screen, widgets: p, mailNames: Desktop.mailNames, kept: kept });
    }

    // ---------- changes. Each gives the name, or throws an error to show ----------
    function ready() { if (!loaded || !Desktop.loaded) throw new Error("still starting, try again") }
    function at(name) { const i = Rules.find(list, name); if (i < 0) throw new Error("no layout called " + (Rules.clean(name).slice(0, 60) || "that")); return i }
    function save(name) {
        ready();
        name = Rules.name(name);
        const i = Rules.find(list, name), over = i >= 0;
        if (over) name = list[i].name;
        else if (list.length >= Rules.MOST) throw new Error("that's " + Rules.MOST + " layouts already, delete one first");
        const l = shot(name, false);
        write((over ? "Saved over " : "Saved ") + name, over ? list.map((o, n) => n === i ? l : o) : [...list, l]);
        return name;
    }
    function use(name) {
        ready();
        const l = list[at(name)], desk = Desktop.arrangement(), before = list;
        shot("x", false);            // so `screen` is right
        if (isNow(l)) { if (!Desktop.on) Desktop.arrange(now, true, Desktop.mailNames); return l.name }
        const kept = keep(list, l);
        if (kept !== list) write("", kept);
        undoing = { text: "Switched to " + l.name, list: before, desk: desk };
        const to = target(l), moved = l.screen && (l.screen[0] !== screen[0] || l.screen[1] !== screen[1]);
        Desktop.arrange(to, true, l.mailNames ?? Desktop.mailNames);
        if (moved) Desktop.looked("");   // things may touch on a smaller screen
        return l.name;
    }
    // the arrangement you have, added as "Before switching" if no layout has it. The last three stay
    function keep(l, spare) {
        if (l.some(o => isNow(o))) return l;
        const mine = l.filter(o => o.kept && o !== spare);
        if (mine.length >= 3) l = l.filter(o => o !== mine[0]);
        return [...l, shot(Rules.free(l, "Before switching"), true)];
    }
    function rename(name, to) {
        ready();
        const i = at(name);
        to = Rules.name(to);
        const other = Rules.find(list, to);
        if (other >= 0 && other !== i) throw new Error("there's already a layout called " + list[other].name);
        if (list[i].name === to) return to;
        const l = Object.assign({}, list[i], { name: to });
        delete l.kept;               // it's yours now
        write("Renamed " + list[i].name, list.map((o, n) => n === i ? l : o));
        return to;
    }
    function remove(name) {
        ready();
        const i = at(name), was = list[i].name;
        write("Deleted " + was, list.filter((o, n) => n !== i));
        return was;
    }
    function undo() {
        ready();
        const u = undoing;
        if (!u) throw new Error("nothing to undo");
        // moved things since the switch? Then that's kept too
        const l = u.desk ? keep(list, null).filter(o => !list.includes(o)) : [];
        write("", [...u.list, ...l.map(o => Object.assign({}, o, { name: Rules.free(u.list, o.name) }))]);
        if (u.desk) Desktop.arrange(u.desk.places, u.desk.on, u.desk.mailNames, true);
        undoing = null;
        return u.text;
    }
    property var wrote: []           // our own last writes: hearing about an older one late changes nothing
    property real wroteAt: 0
    function write(text, l) {
        undoing = text ? { text: text, list: list, desk: null } : null;
        if (bad.trim()) { aside.path = Lumen.home + "/.config/lumen/layouts-unreadable-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".json"; aside.setText(bad) }
        bad = "";
        list = l;
        const out = JSON.stringify({ layouts: l }, null, 2) + "\n";
        wrote = [out, ...wrote].slice(0, 20); wroteAt = Date.now();
        file.setText(out);   // (written beside it, then moved into place)
    }

    // `lumen layout`: answers with JSON, or "error: why"
    function command(what, name, to) {
        try {
            if (what === "list") return JSON.stringify(list.map(l => ({ name: l.name, saved: l.saved, current: l.name === current, kept: l.kept === true, widgets: Object.keys(l.widgets).filter(id => l.widgets[id].on) })));
            const done = what === "save" ? save(name) : what === "use" ? use(name) : what === "rename" ? rename(name, to) : what === "delete" ? remove(name) : what === "undo" ? undo() : null;
            if (done === null) return "error: use save, use, rename, delete, undo or list";
            return JSON.stringify(what === "undo" ? { undone: done } : { name: done });
        } catch (e) { return "error: " + e.message }
    }

    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/layouts.json"
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: root.loaded = true   // no file yet
        onLoaded: {
            const t = text();
            if (Date.now() - root.wroteAt < 3000 && root.wrote.includes(t)) return;
            try {
                const l = Rules.read(t);
                if (JSON.stringify(l) !== JSON.stringify(root.list)) { root.list = l; root.undoing = null }
                root.bad = "";
            } catch (e) { root.bad = t || " "; console.warn("lumen: bad layouts.json", e) }   // what's in memory stays
            root.loaded = true;
        }
    }
    FileView { id: aside; printErrors: false; preload: false }
}
