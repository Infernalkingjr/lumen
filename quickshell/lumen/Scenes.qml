pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "SceneRules.js" as Rules
import "LayoutRules.js" as Names
import "ReadyScenes.js" as Ready

// Scenes: the whole desktop saved as one thing, in ~/.config/lumen/scenes.json, and switched to in one go.
// Nothing is ever closed: windows that don't belong are put with the hidden ones, and undo brings them back.
Singleton {
    id: root
    property var list: []
    property bool loaded: false
    property string bad: ""
    property var before: null        // what there was before the last switch
    property string undoing: ""      // what undo takes back, in words
    property var beforeList: null    // or the list before a change to it
    property string current: ""      // the last one switched to
    readonly property bool busy: phase !== ""
    readonly property var trial: Extras.on("forumscenes") ? ScenesTrial : null      // one from the forum that goes back by itself. Also after a restart
    // the ones that come with Lumen, and the desktop from before one of them: that's always kept
    readonly property var made: Ready.scenes(Lumen.wallDir)
    readonly property var offers: made.filter(r => Names.find(list, r.name) < 0 && !gone.includes(r.wallpaper))
    // someone can delete a wallpaper, and then its scene isn't there either
    property var gone: []
    Process {
        id: look4; running: true
        command: ["sh", "-c", 'for f; do [ -s "$f" ] || printf "%s\\n" "$f"; done', "sh", ...root.made.map(r => r.wallpaper)]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n").filter(f => f); if (JSON.stringify(l) !== JSON.stringify(root.gone)) root.gone = l } }
    }
    Connections { target: Lumen; function onThumbsVersionChanged() { look4.running = true } }
    property var mine: null
    readonly property string mineName: "Your own desktop"
    readonly property var inReady: made.find(r => isNow(r)) ?? null
    readonly property var all: [...(inReady && mine ? [mine] : []), ...list, ...offers]
    function isNow(s) { return s.ready ? s.theme === Lumen.themeId && s.wallpaper === Lumen.wallpaper : s.name === current && !inReady }
    function find(name) { const n = Names.clean(name).toLowerCase(); return n === mineName.toLowerCase() && mine ? mine : list.find(s => s.name.toLowerCase() === n) ?? offers.find(s => s.name.toLowerCase() === n) ?? list[at(name)] }

    function ready() { if (!loaded || !Desktop.loaded || !Prefs.loaded) throw new Error("still starting, try again"); if (busy) throw new Error("still switching") }
    function at(name) { const i = Names.find(list, name); if (i < 0) throw new Error("no scene called " + (Names.clean(name).slice(0, 60) || "that")); return i }
    function has(s, part) { return Rules.has(s, part) }

    // ---------- what the desktop is now ----------
    function snap(name) {
        return { name: name, saved: Qt.formatDateTime(new Date(), "yyyy-MM-ddTHH:mm"), theme: Lumen.themeId, wallpaper: Lumen.wallpaper, cursor: Lumen.cursorId, lock: Lumen.lockId,
                 prefs: Rules.prefs(Prefs.saved), colours: { bg: String(Theme.bg), surface: String(Theme.surface), accent: String(Theme.accent), text: String(Theme.text) },
                 layout: Layouts.shot("x", false), widgetsOn: Desktop.on, apps: [], focus: Hyprland.focusedWorkspace?.id ?? 1, dnd: Lumen.dnd, others: "hide", off: [] };
    }
    // asks Hyprland what's open now. The list Quickshell keeps can be a moment old
    property var asked: []
    function windows(then) { asked = [...asked, then]; if (!clients.running) clients.running = true }
    Process {
        id: clients
        command: ["sh", "-c", "hyprctl clients -j && echo @@@ && hyprctl monitors -j"]
        stdout: StdioCollector { id: clientsOut }
        onExited: {
            let l = [], m = {};
            try { const [a, b] = clientsOut.text.split("\n@@@\n"); l = JSON.parse(a); for (const o of JSON.parse(b)) m[o.id] = o } catch (e) { console.warn("lumen: couldn't read the windows", e) }
            const all = root.asked; root.asked = [];
            for (const f of all) f(l, m);
        }
    }

    // ---------- changes. Each gives the name, or throws an error to show ----------
    function save(name) {
        ready();
        name = Rules.name(name);
        const i = Names.find(list, name), over = i >= 0;
        if (!over && list.length >= Rules.MOST) throw new Error("that's " + Rules.MOST + " scenes already, delete one first");
        const s = snap(over ? list[i].name : name);
        if (over) { s.others = list[i].others; s.off = list[i].off }
        write((over ? "Saved over " : "Saved ") + s.name, over ? list.map((o, n) => n === i ? Rules.scene(s) : o) : [...list, Rules.scene(s)]);
        current = s.name;
        windows((l, m) => {
            const n = Names.find(list, s.name);
            if (n >= 0) store(list.map((o, k) => k === n ? Rules.scene(Object.assign({}, o, { apps: Rules.open(l, m) })) : o));
        });
        return s.name;
    }
    function rename(name, to) {
        ready();
        const i = at(name), other = Names.find(list, to = Rules.name(to));
        if (other >= 0 && other !== i) throw new Error("there's already a scene called " + list[other].name);
        if (current === list[i].name) current = to;
        write("Renamed " + list[i].name, list.map((o, n) => n === i ? Object.assign({}, o, { name: to }) : o));
        return to;
    }
    function remove(name) { ready(); const i = at(name), was = list[i].name; write("Deleted " + was, list.filter((o, n) => n !== i)); return was }
    // part of a scene on or off, or what happens to other windows
    function change(name, what) {
        ready();
        const i = at(name), s = list[i];
        const o = what === "others" ? { others: s.others === "hide" ? "stay" : "hide" } : { off: s.off.includes(what) ? s.off.filter(p => p !== what) : [...s.off, what] };
        store(list.map((x, n) => n === i ? Rules.scene(Object.assign({}, s, o)) : x));
        return s.name;
    }
    function dropApp(name, n) { ready(); const i = at(name); store(list.map((x, k) => k === i ? Object.assign({}, x, { apps: x.apps.filter((a, m) => m !== n) }) : x)) }
    function add(json) {             // from a friend, through `lumen scene add`
        ready();
        if (list.length >= Rules.MOST) throw new Error("that's " + Rules.MOST + " scenes already, delete one first");
        const s = Rules.scene(JSON.parse(json));
        s.name = Names.free(list, s.name); s.apps = [];
        write("Added " + s.name, [...list, s]);
        return s.name;
    }
    function use(name) {
        ready();
        let s = find(name);
        if (s.ready) {
            if (!inReady) { const m = snap(mineName); delete m.dnd; mine = Rules.scene(m); store(list) }
            // from one to the next: the cursor someone picked themselves, not the last scene's
            s = Ready.dressed(s, Prefs.saved, inReady && mine ? mine.cursor : Lumen.cursorId);
        }
        begin(s, () => { current = s.name; undoing = "Switched to " + s.name });
        return s.name;
    }
    function undo() {
        ready();
        if (!undoing) throw new Error("nothing to undo");
        const what = undoing, b = before, l = beforeList;
        undoing = ""; before = null; beforeList = null;
        if (l) { store(l); return what }
        begin(b.scene, () => { current = ""; undoing = ""; before = null }, b.places);
        return what;
    }
    function step(by) { if (list.length) use(list[(Names.find(list, current) + by + list.length) % list.length].name) }

    // ---------- switching ----------
    // cover: a picture of the screen lies on top. change: everything underneath becomes the new scene. reveal: the picture opens
    property string phase: ""        // "" | cover | change | reveal
    property var going: null         // { scene, done, places }
    readonly property bool morph: Prefs.animations && !Game.on && !LowPower.on
    property int covered: 0
    signal reveal()
    function begin(scene, done, places) {
        Lumen.close();
        going = { scene: scene, done: done, places: places ?? null };
        covered = 0; phase = "cover";
        coverLimit.interval = morph ? 900 : 1; coverLimit.restart();
    }
    // something else that changes the look, behind the same picture. change gives what `lumen look` should do, or null
    function through(change, done) {
        if (busy) return;
        going = { change: change, done: done };
        covered = 0; phase = "cover";
        coverLimit.interval = morph ? 900 : 1; coverLimit.restart();
    }
    function expect(app, ws) { waiting = [...waiting, { app: app, ws: ws, until: Date.now() + 40000 }]; if (!mons.width) windows((l, m) => { mons = Object.values(m)[0] ?? {} }) }
    function isCovered() { if (phase === "cover" && ++covered >= Quickshell.screens.length) { coverLimit.stop(); makeChange() } }
    Timer { id: coverLimit; onTriggered: root.makeChange() }   // a screen that can't be copied doesn't hold it up
    function makeChange() {
        if (phase !== "cover") return;
        phase = "change";
        if (going.change) {
            let l = null; try { l = going.change() } catch (e) { console.warn("lumen: scene:", e) }
            if (l) { look.command = [Lumen.bin, "look", JSON.stringify(l)]; look.running = true; lookLimit.restart() } else settle.restart();
            return;
        }
        windows((l, m) => {
            const s = going.scene, was = { scene: Rules.scene(snap("x")), places: l.map(c => ({ address: c.address, ws: c.workspace.name, focus: c.focusHistoryID })) };
            was.scene.others = "stay";
            try {
                if (Rules.has(s, "look") && s.prefs) Prefs.replace(Rules.PREFS, s.prefs);
                if (Rules.has(s, "widgets")) { Desktop.arrange(Layouts.target(s.layout), s.widgetsOn, s.layout.mailNames ?? Desktop.mailNames); Desktop.looked("") }
                if (s.dnd !== undefined && !s.off.includes("look")) Lumen.dnd = s.dnd;
                if (going.places) back(going.places, l); else if (Rules.has(s, "apps")) arrange(s, l, m);
            } catch (e) { console.warn("lumen: scene:", e) }
            before = was; beforeList = null;
            going.done();
            if (Rules.has(s, "look")) { look.command = [Lumen.bin, "look", JSON.stringify({ theme: s.theme, wallpaper: s.wallpaper ?? "", cursor: s.cursor ?? "", lock: s.lock ?? "" })]; look.running = true; lookLimit.restart() }
            else settle.restart();
        });
    }
    Process { id: look; onExited: root.changed() }
    Timer { id: lookLimit; interval: 6000; onTriggered: root.changed() }
    function changed() { if (phase === "change") { lookLimit.stop(); settle.restart() } }
    // the wallpaper fades and widgets move for a moment. The picture hides that
    Timer { id: settle; interval: root.morph ? 760 : 10; onTriggered: { if (root.going?.change) root.going.done(); root.phase = "reveal"; root.reveal(); end.restart() } }
    Timer { id: end; interval: root.morph ? 1250 : 10; onTriggered: { root.phase = ""; root.going = null } }

    // ---------- windows ----------
    function ok(a) { return /^0x[0-9a-f]+$/i.test(a ?? "") }
    function send(address, ws) { if (ok(address)) Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${ws}", follow = false, window = "address:${address}" })`) }
    function shape(address, a, m, floating, full) {
        if (!ok(address)) return;
        const w = `window = "address:${address}"`;
        if (a.box && m) {
            const sw = m.width / m.scale, sh = m.height / m.scale;
            if (!floating) Hyprland.dispatch(`hl.dsp.window.float({ action = "set", ${w} })`);
            Hyprland.dispatch(`hl.dsp.window.resize({ x = ${Math.round(a.box[2] * sw)}, y = ${Math.round(a.box[3] * sh)}, ${w} })`);
            Hyprland.dispatch(`hl.dsp.window.move({ x = ${Math.round(m.x + a.box[0] * sw)}, y = ${Math.round(m.y + a.box[1] * sh)}, ${w} })`);
        } else if (floating && !a.box) Hyprland.dispatch(`hl.dsp.window.float({ action = "unset", ${w} })`);
        if (Boolean(a.full) !== full) Hyprland.dispatch(`hl.dsp.window.fullscreen({ mode = "fullscreen", action = "${a.full ? "set" : "unset"}", ${w} })`);
    }
    property var waiting: []         // apps that are starting: { app, ws, box, until }
    property var mons: ({})
    function arrange(s, l, m) {
        const p = Rules.plan(s, l, Hidden.place), mon = Object.values(m).find(o => o.focused) ?? Object.values(m)[0];
        mons = mon ?? {};
        if (s.others === "hide") for (const c of p.others) Hidden.hide(c.address.replace(/^0x/, ""));
        for (const x of p.move) { if (x.window.workspace.id !== x.to.ws) send(x.window.address, x.to.ws); shape(x.window.address, x.to, m[x.window.monitor] ?? mon, x.window.floating, x.window.fullscreen > 0) }
        waiting = p.start.map(a => Object.assign({ until: Date.now() + 40000 }, a));
        for (const a of p.start) DesktopEntries.heuristicLookup(a.app)?.execute();
        go(s.focus);
        if (p.start.length) again.restart();
    }
    function go(ws) { if (ws > 0) Hyprland.dispatch(`hl.dsp.focus({ workspace = "${ws}" })`) }
    // an app that opens takes the screen along to where it is, so come back once
    Timer { id: again; interval: 2500; onTriggered: if (root.current) { const s = root.list.find(o => o.name === root.current); if (s?.focus) root.go(s.focus) } }
    function back(places, l) {
        for (const c of l) {
            const p = places.find(p => p.address === c.address);
            if (p && p.ws !== c.workspace.name) { if (p.ws === Hidden.place) Hidden.hide(c.address.replace(/^0x/, "")); else send(c.address, p.ws) }
        }
        go(going.scene.focus);
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "openwindow" || !root.waiting.length) return;
            const p = e.data.split(","), a = root.waiting.find(w => w.app === p[2] && w.until > Date.now());
            root.waiting = root.waiting.filter(w => w !== a && w.until > Date.now());
            if (a) { const id = "0x" + p[0].replace(/^0x/, ""); root.send(id, a.ws); root.shape(id, a, root.mons, false, false) }
        }
    }

    // ---------- the file ----------
    property var wrote: []
    property real wroteAt: 0
    function write(text, l) { undoing = text; beforeList = list; before = null; store(l) }
    function store(l) {
        if (bad.trim()) { aside.path = Lumen.home + "/.config/lumen/scenes-unreadable-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".json"; aside.setText(bad) }
        bad = ""; list = l;
        const out = JSON.stringify(mine ? { scenes: l, mine: mine } : { scenes: l }, null, 2) + "\n";
        wrote = [out, ...wrote].slice(0, 20); wroteAt = Date.now();
        file.setText(out);
    }
    // `lumen scene`: answers with JSON, or "error: why"
    function command(what, name, to) {
        try {
            if (what === "list") return JSON.stringify(list.map(s => ({ name: s.name, saved: s.saved, current: s.name === current, apps: s.apps.map(a => a.app), off: s.off, others: s.others })));
            if (what === "ready") return JSON.stringify(offers.map(s => ({ name: s.name, about: s.about, current: isNow(s) })));
            if (what === "read") return JSON.stringify(list[at(name)]);
            const done = what === "save" ? save(name) : what === "use" ? use(name) : what === "rename" ? rename(name, to) : what === "delete" ? remove(name) : what === "undo" ? undo()
                : what === "add" ? add(name) : what === "change" && ["look", "widgets", "apps", "others"].includes(to) ? change(name, to) : null;
            if (done === null) return "error: use save, use, rename, delete, undo or list";
            return JSON.stringify(what === "undo" ? { undone: done } : { name: done });
        } catch (e) { return "error: " + (e instanceof SyntaxError ? "that isn't a scene" : e.message) }
    }
    signal note(string text, bool bad)
    function share(name) { if (!tool.running) { tool.command = [Lumen.bin, "scene", "share", name]; tool.running = true } }
    function paste() { if (!tool.running) { tool.command = [Lumen.bin, "scene", "add", "paste"]; tool.running = true } }
    Process {
        id: tool
        stderr: StdioCollector { id: toolErr }
        onExited: code => {
            if (code !== 0) root.note(toolErr.text.trim().split("\n").pop().replace(/^lumen: /, "").replace(/^./, c => c.toUpperCase()), true);
            else root.note(command[2] === "share" ? "Copied, so you can paste it to a friend. It's in Downloads too" : "Added", false);
        }
    }
    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/scenes.json"
        printErrors: false; atomicWrites: true; watchChanges: true
        onFileChanged: reload()
        onLoadFailed: root.loaded = true
        onLoaded: {
            const t = text();
            if (Date.now() - root.wroteAt < 3000 && root.wrote.includes(t)) return;
            try { const l = Rules.read(t); if (JSON.stringify(l) !== JSON.stringify(root.list)) { root.list = l; root.undoing = "" } root.mine = Rules.mine(t); root.bad = "" }
            catch (e) { root.bad = t || " "; console.warn("lumen: bad scenes.json", e) }
            root.loaded = true;
        }
    }
    FileView { id: aside; printErrors: false; preload: false }
}
