pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "BindRules.js" as Rules

// Shortcuts of extras. They're bound while Lumen runs and never written into anybody's config, and a key that already does
// something is left alone: `trouble` says what it does. Hyprland keeps a list of them, so they
// can be taken away one by one. A list of names, not of the binds themselves: Hyprland falls over when one of those is unbound twice.
Singleton {
    id: root
    property var wants: ({})         // id → { key, lua, desc, opts }
    property var trouble: ({})       // id → what's in the way
    property var all: []             // every shortcut that isn't an extra's: { key, id, desc }
    property bool read: false
    property var moves: []           // shortcuts that were changed, see Shortcuts.qml
    readonly property var named: { const o = {}; for (const b of listed) o[Rules.id(b.keys)] = b.desc; return o }
    property var listed: []          // Lumen's own list, for shortcuts that carry no name themselves
    function what(b) { return b.desc || named[b.id] || "something else" }
    function taken(key, but) { const i = Rules.id(key); return all.find(b => b.id === i && !b.release) ?? null }

    function note(extra) { return Object.keys(trouble).filter(k => k.startsWith("x-" + extra + "-")).map(k => trouble[k])[0] ?? "" }
    function run(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]) }
    // extras' Lua says something back with hl.dsp.event("lumen:pin:on")
    signal told(string what, string rest)
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name !== "custom" || !e.data.startsWith("lumen:")) return; const s = e.data.slice(6), i = s.indexOf(":"); root.told(i < 0 ? s : s.slice(0, i), i < 0 ? "" : s.slice(i + 1)) } }

    function put(id, w) { const o = Object.assign({}, wants); if (w && w.key && Rules.ok(w.key)) o[id] = w; else delete o[id]; wants = o; sync() }
    function drop(id) { put(id, null) }
    function sync() { soon.restart() }
    Timer { id: soon; interval: 60; onTriggered: if (clear.running || bind.running) restart(); else clear.running = true }
    // first take all of them away, then see what's there
    Process {
        id: clear
        command: ["sh", "-c", "hyprctl eval 'for _, k in ipairs(_lumen_keys or {}) do hl.unbind(k) end _lumen_keys = {}' >/dev/null; hyprctl binds"]
        stdout: StdioCollector { id: out }
        onExited: {
            root.all = Rules.read(out.text); root.read = true;
            const bad = {}, had = {}, kept = []; let lua = "";
            // the ones somebody moved: what had the key lets go, unless the new one is taken
            for (const m of root.moves) {
                const a = Rules.CAN.find(a => a.id === m.do), was = m.was ? Rules.id(m.was) : "", new_ = m.key ? Rules.id(m.key) : "", off = b => { lua += `hl.unbind("${b.key}") `; root.all = root.all.filter(x => x !== b) };
                const there = root.all.filter(b => b.id === new_ && b.id !== was && !b.release);
                if (new_ && had[new_]) { bad["move " + m.do + m.was] = Rules.name(m.key) + " is also used by: " + had[new_]; continue }
                if (there.length && !m.over) { bad["move " + m.do + m.was] = Rules.name(m.key) + " already does: " + root.what(there[0]); continue }
                root.all.filter(b => was && b.id === was && Rules.can(root.what(b))?.id === m.do).forEach(off); there.forEach(off);
                if (!new_) continue;
                had[new_] = a.name; lua += `table.insert(_lumen_keys, "${m.key}") hl.bind("${m.key}", ${a.lua}, { description = ${JSON.stringify(a.name)} }) `;
                kept.push({ key: m.key, id: new_, desc: a.name, release: false, move: m });
            }
            root.all = [...root.all, ...kept];
            for (const id of Object.keys(root.wants)) {
                const w = root.wants[id], i = Rules.id(w.key), t = root.taken(w.key);
                if (t) { bad[id] = Rules.name(w.key) + " already does: " + root.what(t); continue }
                if (had[i] && !w.also) { bad[id] = Rules.name(w.key) + " is also used by: " + had[i]; continue }
                had[i] = w.desc;
                lua += `table.insert(_lumen_keys, "${w.key}") hl.bind("${w.key}", ${w.lua}, { description = ${JSON.stringify(w.desc)}${w.opts ? ", " + w.opts : ""} }) `;
            }
            root.trouble = bad;
            if (lua) { bind.command = ["hyprctl", "eval", lua]; bind.running = true }
        }
    }
    Process { id: bind; stdout: StdioCollector { id: said } onExited: if (!/^ok/.test(said.text.trim())) console.warn("lumen: shortcuts:", said.text.trim()) }
    // a reload brings back only the config's. The switcher and the action button take theirs first
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") later.restart() } }
    Timer { id: later; interval: 400; onTriggered: { root.sync(); root.reloaded() } }
    signal reloaded()                // extras that told Hyprland something else say it again
    FileView { path: Lumen.home + "/.cache/lumen/keybinds.json"; printErrors: false; watchChanges: true; onFileChanged: reload(); onLoaded: { try { root.listed = JSON.parse(text()).filter(b => b.keys && b.desc) } catch (e) {} } }
    Component.onCompleted: sync()

    // While somebody presses a new key, Hyprland keeps its hands off all of them. It lets go by itself after 12 seconds, whatever happens to Lumen
    function listen(on) {
        Quickshell.execDetached(["hyprctl", "eval", on
            ? 'if not _lumen_sub then _lumen_sub = true hl.define_submap("lumen-pick", function() hl.bind("code:247", hl.dsp.no_op()) end) end hl.dispatch(hl.dsp.submap("lumen-pick")) if _lumen_pick then _lumen_pick:set_enabled(false) end _lumen_pick = hl.timer(function() if hl.get_current_submap() == "lumen-pick" then hl.dispatch(hl.dsp.submap("reset")) end end, { timeout = 12000, type = "oneshot" })'
            : 'if hl.get_current_submap() == "lumen-pick" then hl.dispatch(hl.dsp.submap("reset")) end']);
    }
}
