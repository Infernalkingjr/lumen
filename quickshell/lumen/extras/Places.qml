import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Hyprland
import ".."

// Where apps open: always on one workspace, or where their window was last. Told to Hyprland while Lumen runs, its config stays as it is.
Scope {
    id: root
    property var saved: ({})         // class → { ws: 0-10, keep, at: [x, y, w, h] }
    property bool loaded: false
    function okClass(c) { return typeof c === "string" && /^[\w][\w.+@ -]{0,79}$/.test(c) }
    function clean(j) {
        const o = {};
        for (const c in j ?? {}) if (okClass(c) && j[c] && typeof j[c] === "object") {
            const s = j[c], ws = Number.isInteger(s.ws) && s.ws >= 1 && s.ws <= 10 ? s.ws : 0, at = Array.isArray(s.at) && s.at.length === 4 && s.at.every(n => Number.isInteger(n) && Math.abs(n) < 30000) ? s.at : null;
            if (ws || s.keep === true) o[c] = { ws: ws, keep: s.keep === true, at: at };
        }
        return o;
    }
    function set(c, change) { if (!loaded || !okClass(c)) return; saved = clean(Object.assign({}, saved, { [c]: Object.assign({ ws: 0, keep: false, at: null }, saved[c], change) })); file.setText(JSON.stringify(saved, null, 2) + "\n"); say() }
    FileView { id: file; path: Lumen.home + "/.config/lumen/places.json"; printErrors: false; blockLoading: true; onLoadFailed: { root.loaded = true; root.say() } onLoaded: { try { root.saved = root.clean(JSON.parse(text())) } catch (e) {} root.loaded = true; root.say() } }

    readonly property string clear: `for _, r in ipairs(_lumen_places or {}) do pcall(function() r:set_enabled(false) end) end _lumen_places = {} if _lumen_place_on then _lumen_place_on:remove() _lumen_place_on = nil end `
    function say() {
        let lua = clear, keep = "";
        for (const c in saved) {
            const s = saved[c], what = [];
            if (s.ws) what.push(`workspace = "${s.ws}"`);
            if (s.keep) { keep += `["${c}"] = true, `; if (s.at) what.push(`float = true, size = { ${s.at[2]}, ${s.at[3]} }, move = { ${s.at[0]}, ${s.at[1]} }`) }
            if (what.length) lua += `table.insert(_lumen_places, hl.window_rule({ match = { class = "^(${c.replace(/[.+]/g, "\\\\$&")})$" }, ${what.join(", ")} })) `;
        }
        // Hyprland says where a window was when it closes. One in the tiling has no place of its own
        if (keep) lua += `local keep = { ${keep}} _lumen_place_on = hl.on("window.close", function(w) if w and keep[w.class] and w.fullscreen == 0 and not w.pinned then local m = w.monitor hl.dispatch(hl.dsp.event("lumen:place:" .. (w.floating and string.format("%d,%d,%d,%d", w.at.x - m.x, w.at.y - m.y, w.size.x, w.size.y) or "tiled") .. "," .. w.class)) end end)`;
        Binds.run(lua);
    }
    Component.onDestruction: Binds.run(clear)
    Connections {
        target: Binds
        function onReloaded() { root.say() }
        function onTold(what, rest) {
            if (what !== "place") return;
            const m = /^(?:tiled|(-?\d+),(-?\d+),(\d+),(\d+)),(.*)$/.exec(rest);
            if (m && root.saved[m[5]]) root.set(m[5], { at: m[1] === undefined ? null : [+m[1], +m[2], +m[3], +m[4]] });
        }
    }
    LazyLoader {
        active: Extras.windows.includes("places")
        ExtraWindow {
            id: win
            extra: "places"; title: "Where apps open"; implicitWidth: 640; implicitHeight: 520
            readonly property var apps: [...new Set([...Hyprland.toplevels.values.map(t => Hidden.app(t)), ...Object.keys(root.saved)])].filter(c => root.okClass(c) && !c.startsWith("org.quickshell")).sort()
            ColumnLayout {
                anchors.fill: parent; spacing: 10
                Label { text: "Where apps open"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
                Label { text: win.apps.length ? "The apps that are open now, and the ones you set before" : "Open an app first, then it's here"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 8; model: win.apps; boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        id: row
                        required property string modelData
                        readonly property var s: root.saved[modelData] ?? { ws: 0, keep: false }
                        width: ListView.view.width; height: 92; radius: Theme.r(16); color: Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
                        IconImage { id: ic; x: 14; y: 12; implicitSize: 26; source: Hidden.icon(row.modelData) }
                        Label { anchors { left: ic.right; leftMargin: 12; verticalCenter: ic.verticalCenter } text: DesktopEntries.heuristicLookup(row.modelData)?.name ?? row.modelData; font.weight: Font.DemiBold }
                        RowLayout {
                            anchors { right: parent.right; rightMargin: 14; verticalCenter: ic.verticalCenter }
                            Label { text: "Where it was last"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                            Switch { on: row.s.keep; onToggled: root.set(row.modelData, { keep: !row.s.keep }) }
                        }
                        Row {
                            x: 14; y: 50; spacing: 5
                            Label { height: 28; text: "Workspace"; color: Theme.subtext; font.pixelSize: Theme.px(11); rightPadding: 8 }
                            Repeater { model: 11; PillButton { required property int index; implicitHeight: 28; text: index ? String(index) : "Any"; primary: row.s.ws === index; onClicked: root.set(row.modelData, { ws: index }) } }
                        }
                    }
                }
                Label { text: "\"Where it was last\" is for windows that float. One in the tiling goes where there's room."; color: Theme.muted; font.pixelSize: Theme.px(11) }
            }
        }
    }
}
