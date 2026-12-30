pragma Singleton
import QtQuick
import Quickshell
import "extras" as All

// extra: how big each panel of the island is, where 1 is as it was made. In ~/.config/lumen/panel-sizes.json
Singleton {
    id: root
    property var sizes: ({})
    readonly property bool blown: Extras.on("panelsize") && Lumen.panel !== "" && of(Lumen.panel) !== 1
    readonly property real least: 0.7
    readonly property real most: 1.6
    All.Kept { id: file; name: Extras.on("panelsize") ? "panel-sizes" : ""; onRead: t => { const j = JSON.parse(t), o = {}; for (const k of Object.keys(j ?? {}).slice(0, 40)) if (/^[a-z]{1,20}$/.test(k) && typeof j[k] === "number" && j[k] >= root.least && j[k] <= root.most) o[k] = j[k]; root.sizes = o } }
    function of(name) { return sizes[name] ?? 1 }
    function set(name, v) { const o = Object.assign({}, sizes); v = Math.round(Math.max(least, Math.min(most, v)) * 50) / 50; if (v === 1) delete o[name]; else o[name] = v; sizes = o; file.keep(o) }
}
