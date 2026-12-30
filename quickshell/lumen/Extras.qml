pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ExtraRules.js" as Rules

// Extras: small things that are all off at first. Each is one file in extras/, and is only loaded while it's on.
// Kept in ~/.config/lumen/extras.json, apart from the settings: scenes and Ask can't touch these.
Singleton {
    id: root
    readonly property var list: Rules.LIST
    readonly property var groups: Rules.GROUPS
    readonly property var packs: Rules.PACKS
    property var saved: ({})         // id → { on, and its own options }
    property bool loaded: false
    property var windows: []         // tools that are open
    readonly property var services: list.filter(e => e.kind === "service" && on(e.id))
    readonly property var walls: list.filter(e => e.kind === "wall" && on(e.id))
    readonly property var skins: list.filter(e => e.skin && on(e.id))      // drawn over the island
    readonly property var tools: list.filter(e => (e.kind === "tool" || e.window) && on(e.id))
    readonly property var pieces: list.filter(e => e.kind === "piece")
    readonly property var widgets: list.filter(e => e.kind === "widget")

    function get(id) { return Rules.get(id) }
    function on(id) { return saved[id]?.on === true }
    // an option's value, or what it starts as
    function opt(id, key) { return Rules.value(id, key, saved[id]?.[key]) }
    function put(id, change) { if (!loaded || !get(id)) return; saved = Rules.clean(Object.assign({}, saved, { [id]: Object.assign({}, saved[id], change) })); save.restart() }
    function setOn(id, v) { const a = v && get(id)?.alone; if (a) for (const e of list) if (e.alone === a && e.id !== id && on(e.id)) setOn(e.id, false); put(id, { on: v }); if (!v) shut(id) }
    function set(id, key, v) { put(id, { [key]: v }) }
    function open(id) { if ((get(id)?.kind === "tool" || get(id)?.window) && on(id) && !windows.includes(id)) windows = [...windows, id] }
    function shut(id) { windows = windows.filter(w => w !== id) }
    function toggle(id) { if (windows.includes(id)) shut(id); else open(id) }

    // what a service can be asked to do: `does: [{ id, name, about, icon }]` in its entry. The launcher lists them, and `qs -c lumen ipc call lumen extra do ID.WHAT`
    readonly property var acts: [].concat(...list.filter(e => e.does && on(e.id)).map(e => e.does.map(d => Object.assign({ extra: e.id }, d))))
    signal act(string id, string what)
    function perform(id, what) { if (!on(id)) return false; asked.id = id; asked.what = what; asked.interval = Lumen.panel ? 400 : 1; Lumen.close(); asked.restart(); return true }       // the panel is gone by then
    Timer { id: asked; property string id; property string what; onTriggered: root.act(id, what) }
    // a small sign on the island while something goes on: { icon, tone, what }, and a click on it asks for `what`
    property var dots: ({})
    function dot(id, d) { const o = Object.assign({}, dots); if (d) o[id] = Object.assign({ id: id }, d); else delete o[id]; dots = o }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/extras.json"
        printErrors: false; watchChanges: true; blockLoading: true
        onFileChanged: reload()
        onLoadFailed: root.loaded = true
        onLoaded: { try { root.saved = Rules.clean(JSON.parse(text())) } catch (e) { console.warn("lumen: bad extras.json", e) } root.loaded = true }
    }
    Timer { id: save; interval: 300; onTriggered: file.setText(JSON.stringify(root.saved, null, 2) + "\n") }
}
