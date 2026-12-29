pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Your own name and picture for an app, and the ones you don't want to see. Only used while the extra "appnames" is on.
Singleton {
    id: root
    property var saved: ({})         // desktop id → { name, icon, hide }
    property bool loaded: false
    property string edit: ""         // the one the window opens on
    readonly property bool on: Extras.on("appnames")
    readonly property bool any: on && Object.keys(saved).length > 0
    function text(v, n) { return typeof v === "string" ? v.replace(/[\x00-\x1f\x7f]/g, "").slice(0, n) : "" }
    function clean(j) {
        const o = {};
        for (const id of Object.keys(j ?? {})) { const s = j[id], c = { name: text(s?.name, 60).trim(), icon: text(s?.icon, 300).trim(), hide: s?.hide === true }; if (id.length < 200 && (c.name || c.icon || c.hide)) o[id] = c }
        return o;
    }
    function set(id, change) { if (!loaded || !id) return; saved = clean(Object.assign({}, saved, { [id]: Object.assign({}, saved[id], change) })); file.setText(JSON.stringify(saved, null, 2) + "\n") }
    // the app as you call it. The app itself when there's nothing to change
    function look(e) {
        const s = any && e ? saved[e.id] : null; if (!s || (!s.name && !s.icon)) return e;
        return { id: e.id, name: s.name || e.name, icon: s.icon || e.icon, genericName: e.genericName, comment: e.comment, keywords: [...e.keywords, e.name], noDisplay: e.noDisplay, runInTerminal: e.runInTerminal, command: e.command, execute: () => e.execute() };
    }
    function hidden(e) { return any && saved[e.id]?.hide === true }
    function list(all) { return !any ? all : all.filter(e => !hidden(e)).map(look) }
    function image(icon) { return /^\//.test(icon ?? "") ? "file://" + icon.split("/").map(encodeURIComponent).join("/") : Quickshell.iconPath(icon ?? "", "application-x-executable") }
    function open(id) { edit = id; Lumen.close(); Extras.shut("appnames"); Qt.callLater(() => Extras.open("appnames")) }
    FileView { id: file; path: Lumen.home + "/.config/lumen/app-looks.json"; printErrors: false; blockLoading: true; watchChanges: true; onFileChanged: reload(); onLoadFailed: root.loaded = true; onLoaded: { try { root.saved = root.clean(JSON.parse(file.text())) } catch (e) {} root.loaded = true } }
}
