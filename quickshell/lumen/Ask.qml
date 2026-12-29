pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "AskRules.js" as Rules
import "PrefRules.js" as PrefRules

// Ask: type what you want and it happens. What can happen is in AskRules.js. All of it can be taken back in one go,
// apart from what is outside the look and the switches: an app that was opened stays open, a task stays on the list.
Singleton {
    id: root
    property string phase: ""        // "" | thinking | doing | done | error | find | setup
    property string asked: ""
    property string say: ""
    property var did: []             // [{ icon, say }]
    property var found: []           // files to pick from
    property var before: null        // what there was, for undo
    property bool undone: false
    readonly property bool canUndo: before !== null && !undone
    property var ai: ({ list: [], use: "" })
    readonly property string aiName: ai.list.find(a => a.id === ai.use)?.name ?? ""
    readonly property string tool: Lumen.home + "/.local/bin/lumen-ask"
    readonly property var player: Play.player

    // the panel opened: fresh facts
    function look() { if (phase !== "thinking" && phase !== "doing") { phase = ""; found = [] } Hyprland.refreshToplevels(); Fonts.readInstalled(); if (!walls.running) walls.running = true; if (!who.running) { who.command = [tool, "list"]; who.running = true } }
    function choose(id) { who.command = [tool, "use", id]; who.running = true }
    Process {
        id: who
        stdout: StdioCollector { id: whoOut }
        onExited: { try { root.ai = JSON.parse(whoOut.text) } catch (e) {} if (root.phase === "setup" && root.aiName) root.think() }
    }
    property var wallNames: []
    Process { id: walls; command: ["find", Lumen.wallDir, "-maxdepth", "1", "-type", "f", "-printf", "%f\n"]
              stdout: StdioCollector { onStreamFinished: root.wallNames = text.split("\n").filter(n => /\.(jpe?g|png|webp|bmp|gif|mp4|webm|mkv|mov|m4v)$/i.test(n)).sort() } }

    function switches() { return { dnd: Lumen.dnd, night: Sys.nightLight, game: Game.on, lowpower: LowPower.on, awake: Sys.caffeine, wifi: Sys.wifiOn, bluetooth: Sys.btOn, widgets: Desktop.on, island: !Lumen.islandHidden, mute: Sys.muted, scrollPad: Scroll.pad, scrollMouse: Scroll.mouse } }
    function windows() {
        return Hyprland.toplevels.values.filter(t => (t.workspace?.id ?? 0) > 0 || Hidden.isHidden(t)).map(t => ({ name: Hidden.name(t), app: Hidden.app(t), address: t.address, ws: t.workspace?.id > 0 ? t.workspace.id : 0,
            active: t.lastIpcObject?.focusHistoryID === 0, floating: t.lastIpcObject?.floating === true, full: (t.lastIpcObject?.fullscreen ?? 0) > 0 }));
    }
    function world() {
        return { themes: Lumen.themes, theme: Lumen.themeId, walls: wallNames, wall: Lumen.wallpaper.split("/").pop(), style: Prefs.style, prefs: Prefs.all, dayTheme: Prefs.dayTheme, nightTheme: Prefs.nightTheme,
                 fonts: [...new Set([...Fonts.own.map(f => f.family), ...Fonts.installed])], widgets: Desktop.all.map(w => ({ id: w.id, name: w.name, on: Desktop.isOn(w.id), look: Desktop.look(w.id) })), looks: Desktop.looks.map(l => l.id),
                 layouts: Layouts.list.map(l => l.name), scenes: Scenes.all.map(s => s.name), apps: DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ id: e.id, name: e.name })), windows: windows(),
                 volume: Math.round(Sys.volume * 100), hasBrightness: Sys.hasBrightness, brightness: Math.round(Sys.brightness * 100), on: switches(), player: player !== null, random: Math.random() };
    }
    // what Enter would do right away, while it's typed
    function preview(text) { return text.trim() ? Rules.simple(text, world()) : null }

    function run(text) {
        text = text.trim().slice(0, 1000);
        if (!text || phase === "thinking" || phase === "doing" || Scenes.busy) return;
        if (/^(undo|undo (that|it)|go back|put it back)$/i.test(text)) { undo(); return }
        asked = text; say = ""; found = []; only = [];
        const now = Rules.simple(text, world());
        if (now) { act(now, ""); return }
        if (ai.use === "off") { fail("I didn't get that, and AI is off"); return }
        if (!aiName) { phase = "setup"; return }
        think();
    }
    // the extra "A scene from a sentence": only what a scene can hold, whatever the AI comes up with
    property var only: []
    function dress(text) {
        text = text.trim().slice(0, 400);
        if (!text || phase === "thinking" || phase === "doing" || Scenes.busy) return;
        asked = text; say = ""; found = []; only = ["theme", "colours", "wall", "style", "pref", "widget", "looks", "layout"];
        if (ai.use === "off") fail("AI is off"); else if (!aiName) phase = "setup"; else think();
    }
    function fail(text) { say = text; phase = "error" }
    function think() {
        phase = "thinking";
        thinker.stdinEnabled = true; thinker.running = true;
        thinker.write(JSON.stringify({ q: only.length ? "Dress the whole desktop so it feels like this. Use only theme or colours, wallpaper, style, setting, widget, looks and layout: " + asked : asked, facts: Rules.facts(world()), before: last }) + "\n");
        thinker.stdinEnabled = false;
    }
    property var last: null          // for "a bit darker": what was asked before, and what came of it
    function stop() { if (phase === "thinking") { phase = ""; thinker.running = false } }
    Process {
        id: thinker
        command: [root.tool, "ask"]
        stdout: StdioCollector { id: thought }
        onExited: {
            if (root.phase !== "thinking") return;
            let r = null; try { r = JSON.parse(thought.text) } catch (e) {}
            if (!r || r.error) { root.fail(r?.error ?? "That didn't work. Try again"); return }
            const p = Rules.plan(r.do, root.world()).filter(a => !root.only.length || root.only.includes(a.kind));
            if (!p.length) { root.fail(r.do?.length ? "That didn't match anything here. Try saying it differently" : r.say || "There's nothing I can do about that"); return }
            root.act(p, r.say);
        }
    }
    function command(text) { run(text); return phase === "error" ? "error: " + say : "ok" }

    // ---------- doing it ----------
    readonly property var backable: ["theme", "wall", "style", "pref", "switch", "level", "widget", "looks", "layout", "scene", "window", "focus"]
    property var todo: []
    function act(list, text) {
        phase = "doing"; say = text; todo = list;
        const c = list.find(a => a.kind === "colours");
        if (!c) { start(); return }
        painter.stdinEnabled = true; painter.running = true; painter.write(JSON.stringify(c.theme)); painter.stdinEnabled = false;
    }
    Process {
        id: painter
        command: [Lumen.bin, "theme", "save"]
        stdout: StdioCollector { id: painted }
        onExited: code => {
            const id = painted.text.trim();
            root.todo = root.todo.map(a => a.kind !== "colours" ? a : code === 0 && /^[a-z0-9-]{1,48}$/.test(id) ? { kind: "theme", id: id, say: a.say, icon: a.icon, made: true } : null).filter(a => a);
            if (code === 0) Lumen.listThemes();
            root.start();
        }
    }
    function start() {
        const list = todo, has = (...k) => list.some(a => k.includes(a.kind));
        if (!list.length) { fail("That didn't work. Try again"); return }
        did = list.filter(a => a.say); if (list.every(a => a.kind === "find")) say = ""; last = { q: asked, did: did.map(a => a.say).join(", ") };
        if (has(...backable)) {
            const s = switches();
            before = { prefs: Prefs.saved, widgets: Desktop.arrangement(), theme: Lumen.themeId, wallpaper: Lumen.wallpaper, look: has("theme", "wall"), style: has("style"), pref: has("style", "pref"), widget: has("widget", "looks", "layout"), scene: has("scene"), focus: has("focus") && !Focus.on,
                       on: list.filter(a => a.kind === "switch").map(a => ({ kind: "switch", key: a.key, on: s[a.key] })), levels: list.filter(a => a.kind === "level").map(a => ({ kind: "level", key: a.key, value: Math.round((a.key === "volume" ? Sys.volume : Sys.brightness) * 100) })),
                       windows: [].concat(...list.filter(a => a.kind === "window").map(a => a.windows.map(w => Object.assign({ way: a.way }, w)))) };
            undone = false;
        }
        const scene = list.find(a => a.kind === "scene");
        if (scene) { rest = list.filter(a => a !== scene && !["theme", "wall", "style"].includes(a.kind)); try { Scenes.use(scene.name) } catch (e) { fail(e.message) } return }
        if (has("theme", "wall", "style")) Scenes.through(() => { change(list); const t = list.filter(a => a.kind === "theme").pop(), w = list.filter(a => a.kind === "wall").pop();
                                                               return t || w ? { theme: t?.id ?? "", wallpaper: w ? Lumen.wallDir + "/" + w.file : "" } : null }, finish);
        else { change(list); finish() }
    }
    property var rest: null
    Connections { target: Scenes; function onBusyChanged() { if (Scenes.busy || !root.rest) return; const l = root.rest; root.rest = null; root.change(l); root.finish() } }
    function finish() { const f = todo.find(a => a.kind === "find"); if (f) { phase = "find"; searcher.command = [tool, "find", f.words]; searcher.running = true } else phase = "done" }
    Process {
        id: searcher
        stdout: StdioCollector { id: searched }
        onExited: { if (root.phase !== "find") return; try { root.found = JSON.parse(searched.text) } catch (e) { root.found = [] } if (!root.found.length) root.fail("No file with that in its name") }
    }
    // programs are never started from here, only shown where they are
    function openFile(f) { Lumen.close(); Quickshell.execDetached(["xdg-open", !f.folder && /\.(desktop|exe|msi|jar|appimage|run|bin|lnk|bat|cmd|com|sh|py|ps1|scr|vbs)$/i.test(f.name) ? f.path.replace(/\/[^/]*$/, "") : f.path]) }

    function flip(key, on) {
        switch (key) {
        case "dnd": Lumen.dnd = on; break;
        case "night": Sys.setNightLight(on); break;
        case "game": if (Game.on !== on) Game.ask(on ? "on" : "off"); break;
        case "lowpower": if (LowPower.on !== on) LowPower.ask(on ? "on" : "off"); break;
        case "awake": Sys.setCaffeine(on); break;
        case "wifi": Sys.setWifi(on); break;
        case "bluetooth": Sys.setBt(on); break;
        case "widgets": if (Desktop.on !== on) Desktop.toggleAll(); break;
        case "island": Lumen.islandHidden = !on; break;
        case "mute": if (Sys.sink?.audio) Sys.sink.audio.muted = on; break;
        case "scrollPad": if (Scroll.pad !== on) Scroll.flipPad(); break;
        case "scrollMouse": if (Scroll.mouse !== on) Scroll.flipMouse(); break;
        }
    }
    function shape(w, way) {
        const at = `window = "address:0x${w.address}"`;
        if ((way === "float" && w.floating) || (way === "tile" && !w.floating)) return;       // asked twice, Hyprland flips it
        if (way === "hide") Hidden.hide(w.address);
        else if (way === "fullscreen") Lumen.dispatch(`hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", ${at} })`);
        else if (way === "window") Lumen.dispatch(`hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", ${at} })`);
        else Lumen.dispatch(`hl.dsp.window.float({ action = "${way === "float" ? "set" : "unset"}", ${at} })`);
    }
    function change(list) {
        for (const a of list) try {
            switch (a.kind) {
            case "style": Prefs.setStyle(a.id); break;
            case "pref": Prefs.set(a.key, a.value); break;
            case "switch": flip(a.key, a.on); break;
            case "level": if (a.key === "volume") Sys.setVolume(a.value / 100); else Sys.setBrightness(a.value / 100); break;
            case "widget": if (a.look) Desktop.setLook(a.id, a.look); if (a.on !== Desktop.isOn(a.id)) Desktop.setOn(a.id, a.on); break;
            case "looks": Desktop.setLooks(a.look); break;
            case "layout": Layouts.use(a.name); break;
            case "saveScene": Scenes.save(a.name); break;
            case "window": for (const w of a.windows) { if (a.way === "fullscreen" && w.full) continue; if (a.way === "move") Scenes.send("0x" + w.address, a.ws); else shape(w, a.way) } break;
            case "focus": Focus.start(a.minutes); break;
            case "remind": Quickshell.execDetached([Lumen.home + "/.local/bin/lumen-do", "remind", String(a.minutes), a.text]); break;
            case "task": Todo.add(a.text); break;
            case "music": if (a.what === "play") player.play(); else if (a.what === "pause") player.pause(); else if (a.what === "next") player.next(); else player.previous(); break;
            case "open": { const e = DesktopEntries.applications.values.find(e => e.id === a.id); if (!e) break; Lumen.close();
                           if (a.ws) Scenes.expect(e.startupClass || e.id, a.ws);
                           if (e.runInTerminal) Quickshell.execDetached(["foot", "-e"].concat(e.command)); else e.execute(); break }
            case "show": if (a.window.ws) Lumen.closeThen(`hl.dsp.focus({ window = "address:0x${a.window.address}" })`); else { Lumen.close(); Hidden.show(a.window.address) } break;
            case "workspace": Lumen.closeThen(`hl.dsp.focus({ workspace = "${a.ws}" })`); break;
            case "page": if (["themes", "walls", "scenes", "widgets", "discover", "apps", "settings", "keys"].includes(a.id)) { Lumen.panel = ""; Lumen.openStudio(a.id) } else if (["wifi", "bluetooth", "sound"].includes(a.id)) Lumen.openControl(a.id);
                         else if (a.id === "clipboard" || a.id === "emoji") Lumen.openLauncher(a.id === "emoji" ? ":" : ";"); else if (a.id === "capture") Lumen.openMenu("capture"); else Lumen.panel = a.id; break;
            case "lock": Lumen.lock(); break;
            }
        } catch (e) { console.warn("lumen: ask:", e) }
    }
    function undo() {
        if (!canUndo || Scenes.busy || phase === "thinking" || phase === "doing") { if (!canUndo) fail("There's nothing to undo"); return }
        const b = before; undone = true; last = null; phase = "doing"; did = []; found = [];
        const back = () => {
            if (b.pref) Prefs.restore(b.prefs);
            if (b.widget) Desktop.arrange(b.widgets.places, b.widgets.on, b.widgets.mailNames, true);
            change([...b.on, ...b.levels]);
            if (b.focus) Focus.stop();
            for (const w of b.windows) {
                if (w.way === "move" || w.way === "hide") { if (w.ws) Scenes.send("0x" + w.address, w.ws); else Hidden.hide(w.address) }
                else if (w.way === "fullscreen") { if (!w.full) shape(w, "window") }
                else if (w.floating !== (w.way === "float")) shape(Object.assign({}, w, { floating: !w.floating }), w.floating ? "float" : "tile");
            }
        };
        const over = () => { say = "Back to how it was"; phase = "done" };
        if (b.scene) { back(); try { Scenes.undo() } catch (e) {} over() }
        else if (b.look || b.style) Scenes.through(() => { back(); return b.look ? { theme: b.theme, wallpaper: b.wallpaper } : null }, over);
        else { back(); over() }
    }
}
