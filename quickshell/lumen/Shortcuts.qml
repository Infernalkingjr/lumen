pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "BindRules.js" as Rules

// Shortcuts somebody changed in Settings. Kept in ~/.config/lumen/keys.json and told to Hyprland while Lumen runs: its config stays as it is,
// so with this off every key does what it did.
Singleton {
    id: root
    property var saved: []
    property bool loaded: false
    property string note: ""
    readonly property var clash: Rules.clashes(Binds.all, b => Binds.what(b))
    // every shortcut that's there: { section, keys, desc, act, move }
    readonly property var rows: {
        const sec = {}; for (const b of Binds.listed) sec[Rules.id(b.keys)] = b;
        const out = [], seen = {};
        for (const b of Binds.all) {
            const l = sec[b.id], desc = b.desc || l?.desc || ""; if (!desc || seen[b.id + desc]) continue; seen[b.id + desc] = true;
            out.push({ section: b.move ? "Changed" : l?.section ?? "Other", keys: b.key, desc: desc, act: Rules.can(desc)?.id ?? "", move: b.move ?? null });
        }
        for (const id in Binds.wants) if (!Binds.trouble[id]) out.push({ section: "Extras", keys: Binds.wants[id].key, desc: Binds.wants[id].desc, act: "", move: null });
        for (const m of saved) if (!m.key || Binds.trouble["move " + m.do + m.was]) out.push({ section: "Changed", keys: m.key || m.was, desc: Rules.CAN.find(a => a.id === m.do).name, act: m.do, move: m, off: true, bad: Binds.trouble["move " + m.do + m.was] ?? "" });
        const have = new Set(out.map(r => r.act));
        for (const a of Rules.CAN) if (!have.has(a.id)) out.push({ section: "No shortcut yet", keys: "", desc: a.name, act: a.id, move: null });
        const order = ["Changed", ...new Set(Binds.listed.map(b => b.section)), "Other", "Extras", "No shortcut yet"];
        return out.sort((a, b) => order.indexOf(a.section) - order.indexOf(b.section));
    }
    // row: the one that's changed, key: its new one, over: also when that key does something else
    function set(row, key, over) {
        const m = row.move, was = m ? m.was : row.keys; if (!loaded) return;
        const l = saved.filter(x => !(x.do === row.act && x.was === was));
        put(Rules.id(key) === Rules.id(was) && was ? l : [...l, { do: row.act, was: was, key: key, over: over === true }]);
    }
    function back(row) { if (row.move) put(saved.filter(x => !(x.do === row.move.do && x.was === row.move.was))) }
    function reset() { put([]) }
    function put(l) { saved = Rules.moves(l); file.setText(JSON.stringify(saved, null, 2) + "\n"); use(true) }
    // keys that were taken away only come back when Hyprland reads its config again
    function use(again) { Binds.moves = Extras.on("keys") ? saved : []; if (again) Quickshell.execDetached(["hyprctl", "reload"]); else Binds.sync() }
    function stop() { const had = Binds.moves.length > 0; Binds.moves = []; if (had) Quickshell.execDetached(["hyprctl", "reload"]) }
    FileView { id: file; path: Lumen.home + "/.config/lumen/keys.json"; printErrors: false; blockLoading: true; onLoadFailed: { root.loaded = true; root.use(false) } onLoaded: { try { root.saved = Rules.moves(JSON.parse(text())) } catch (e) {} root.loaded = true; root.use(false) } }
}
