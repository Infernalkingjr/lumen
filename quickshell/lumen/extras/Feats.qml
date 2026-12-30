import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Qt.labs.folderlistmodel
import ".."
import "feats.js" as Rules

// Counts what you do, tells you when you've reached something, and shows them all in a window. The counts stay in ~/.config/lumen/feats.json
Scope {
    id: f
    property var s: Rules.clean(null)
    property bool ready: false
    property bool first: true        // what was already there when it's switched on comes without a pile of messages
    readonly property int got: Object.keys(s.got).length
    Kept { id: kept; name: "feats"; onRead: t => { f.s = Rules.clean(JSON.parse(t)); f.first = false } }
    Timer { interval: 2500; running: true; onTriggered: { f.themeWas = Theme.name; f.ready = true; f.look(); f.first = false } }
    function put(k, n) {
        if (!ready || n === s.count[k]) return;
        s = Object.assign({}, s, { count: Object.assign({}, s.count, { [k]: n }) }); check();
    }
    function add(k) { put(k, s.count[k] + 1) }
    function most(k, n) { if (n > s.count[k]) put(k, n) }
    function check() {
        const l = Rules.fresh(s); if (l.length) { const got = Object.assign({}, s.got); for (const x of l) got[x.id] = Date.now(); s = Object.assign({}, s, { got: got }); if (!first) for (const x of l.slice(-2)) Quickshell.execDetached(["notify-send", "-a", "Achievements", x.name, x.about]) }
        kept.keep(s);
    }
    function look() {
        if (!ready) return;
        const now = new Date(), day = Qt.formatDate(now, "yyyy-MM-dd"), h = now.getHours();
        put("shots", shots.count); put("walls", Walls.count); put("extras", Extras.list.filter(e => Extras.on(e.id)).length);
        most("windows", Hyprland.toplevels.values.length); most("spaces", new Set(Hyprland.toplevels.values.map(t => t.workspace?.id).filter(i => i > 0)).size);
        if (s.day !== day) { s = Object.assign({}, s, { day: day }); add("days") }
        if (h === 3 && s.night !== day && !Sys.locked && !idle.isIdle) { s = Object.assign({}, s, { night: day }); add("nights") }
        if (Sys.hasBattery && Sys.battery > 0 && Sys.battery <= 3) most("empty", 1);
    }
    IdleMonitor { id: idle; timeout: 300 }
    Timer { interval: 30000; repeat: true; running: f.ready; onTriggered: { if (!shots.count) { const at = shots.folder; shots.folder = ""; shots.folder = at } f.look() } }      // the folder may not have been there yet
    FolderListModel { id: shots; folder: "file://" + Lumen.home + "/Pictures/Screenshots"; showDirs: false; nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]; onCountChanged: later.restart() }
    Timer { id: later; interval: 800; onTriggered: f.look() }
    property int did: Todo.done
    Connections { target: Todo; function onDoneChanged() { if (Todo.done === f.did + 1) f.add("tasks"); f.did = Todo.done } }
    property real endsAt: 0
    Connections { target: Focus; function onOnChanged() { if (Focus.on) f.endsAt = 1; else if (f.endsAt && Focus.end === 0 && f.near) f.add("focus"); f.near = false } function onLeftChanged() { if (Focus.on) f.near = Focus.left <= 2 } }
    property bool near: false
    property string themeWas: ""
    Connections { target: Theme; function onNameChanged() { if (f.ready && Theme.name !== f.themeWas) { f.themeWas = Theme.name; f.add("themes") } } }
    readonly property string song: Play.has ? Play.title + "\n" + Play.artist : ""
    onSongChanged: heard.restart()
    Timer { id: heard; interval: 30000; running: false; onTriggered: if (f.song && Play.playing) f.add("songs") }

    LazyLoader {
        active: Extras.windows.includes("feats")
        ExtraWindow {
            extra: "feats"; title: "Achievements"; implicitWidth: 640; implicitHeight: 600
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Achievements"; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true }
                    Label { text: f.got + " of " + Rules.FEATS.length; color: Theme.subtext; font.features: { "tnum": 1 } }
                }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: grid.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    Grid {
                        id: grid
                        width: parent.width; columns: 2; spacing: 8
                        Repeater {
                            model: Rules.FEATS
                            Rectangle {
                                id: c
                                required property var modelData
                                readonly property bool has: !!f.s.got[modelData.id]
                                readonly property int n: Math.min(modelData.to, f.s.count[modelData.of])
                                width: (grid.width - 8) / 2; height: 74; radius: Theme.r(18); color: has ? Theme.alpha(Theme.accent, 0.16) : Theme.alpha(Theme.text, 0.05)
                                Rectangle { id: seal; x: 13; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48; radius: Theme.r(24); color: c.has ? Theme.accent : Theme.alpha(Theme.text, 0.07); Icon { anchors.centerIn: parent; name: c.modelData.icon; size: 24; filled: c.has; color: c.has ? Theme.accentFg : Theme.muted } }
                                Column {
                                    anchors { left: seal.right; leftMargin: 12; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 3
                                    Label { width: parent.width; text: c.modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight; color: c.has ? Theme.text : Theme.subtext }
                                    Label { width: parent.width; text: c.has ? c.modelData.about + " · " + Qt.formatDate(new Date(f.s.got[c.modelData.id]), "d MMM yyyy") : c.modelData.about; font.pixelSize: Theme.px(11); elide: Text.ElideRight; color: Theme.subtext }
                                    Rectangle { visible: !c.has && c.modelData.to > 1; width: parent.width; height: 4; radius: 2; color: Theme.alpha(Theme.text, 0.1); Rectangle { width: parent.width * c.n / c.modelData.to; height: 4; radius: 2; color: Theme.accent } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
