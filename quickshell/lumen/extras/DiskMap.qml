import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Folders and files as boxes, as big as what they take. Click a folder to go in. It only looks, nothing can be deleted here.
ExtraWindow {
    id: win
    extra: "diskmap"; title: "What takes space"; implicitWidth: 860; implicitHeight: 640
    property var tree: null
    property var at: []              // the folders gone into
    property var info: null
    property int files: 0
    property string problem: ""
    property string top: Lumen.home
    readonly property var here: at.length ? at[at.length - 1] : tree
    readonly property string path: !info ? "" : [info.path.replace(/\/$/, ""), ...at.map(f => f.n)].join("/") || "/"
    function size(n) { return n >= 1e12 ? (n / 1e12).toFixed(2) + " TB" : n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : n >= 1e6 ? Math.round(n / 1e6) + " MB" : Math.max(1, Math.round(n / 1e3)) + " kB" }
    function look(p) { top = p; tree = null; at = []; info = null; files = 0; problem = ""; if (scan.running) { scan.again = true; scan.running = false } else scan.running = true }
    Component.onCompleted: look(top)
    Process {
        id: scan
        property bool again: false
        command: ["nice", "-n", "15", Jobs.tool, "space", win.top]
        stdout: SplitParser { onRead: line => { try { const j = JSON.parse(line); if (j.files) win.files = j.files; else if (j.error) win.problem = j.error; else { win.info = j; win.tree = j.tree } } catch (e) {} } }
        onExited: if (again) { again = false; Qt.callLater(() => scan.running = true) }
    }
    // boxes as close to square as they get: each row takes as many as make it better
    function boxes(f, W, H) {
        if (!f || W < 10 || H < 10) return [];
        const l = [...(f.k ?? []).map(k => ({ n: k.n, s: k.s, d: k.d, f: k })), ...(f.r > 0 ? [{ n: "Everything smaller", s: f.r, rest: true }] : [])].filter(k => k.s > f.s * 0.002).sort((a, b) => b.s - a.s);
        const sum = l.reduce((a, k) => a + k.s, 0), out = []; if (!sum) return [];
        const k = W * H / sum; let x = 0, y = 0, w = W, h = H, i = 0;
        while (i < l.length) {
            const side = Math.min(w, h); let row = [], area = 0, worst = Infinity;
            while (i + row.length < l.length) {
                const a = l[i + row.length].s * k, na = area + a, all = [...row, a], t = na / side, bad = Math.max(...all.map(v => Math.max(v / t / t, t * t / v)));
                if (bad > worst) break;
                worst = bad; row = all; area = na;
            }
            const t = area / side; let p = 0;
            for (const a of row) { const len = a / t; out.push(Object.assign({ i: i }, l[i], w >= h ? { x: x, y: y + p, w: t, h: len } : { x: x + p, y: y, w: len, h: t })); p += len; i++ }
            if (w >= h) { x += t; w -= t } else { y += t; h -= t }
        }
        return out;
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: win.here ? (win.at.length ? win.here.n : win.top === "/" ? "The whole disk" : "Your files") + ", " + win.size(win.here.s) : "What takes space"; warn: win.problem !== ""
            about: win.problem || (win.info ? win.size(win.info.free) + " free of " + win.size(win.info.total) + (win.info.blocked ? ". " + win.info.blocked + " folders can only be read by the system" : "") : "Looking, " + win.files.toLocaleString(Qt.locale("en"), "f", 0) + " files so far")
            PillButton { visible: win.at.length > 0; icon: "arrow_back"; text: "Back"; onClicked: win.at = win.at.slice(0, -1) }
            PillButton { visible: win.info !== null; icon: "folder_open"; text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", win.path]) }
            PillButton { text: "Your files"; primary: win.top !== "/"; onClicked: win.look(Lumen.home) }
            PillButton { text: "Whole disk"; primary: win.top === "/"; onClicked: win.look("/") }
        }
        Item {
            id: map
            Layout.fillWidth: true; Layout.fillHeight: true
            Repeater {
                model: win.boxes(win.here, map.width, map.height)
                Rectangle {
                    id: box
                    required property var modelData
                    readonly property bool folder: modelData.d === 1 && (modelData.f?.k?.length ?? 0) > 0
                    x: modelData.x + 2; y: modelData.y + 2; width: Math.max(2, modelData.w - 4); height: Math.max(2, modelData.h - 4); radius: Math.min(Theme.r(12), width / 4, height / 4)
                    color: modelData.rest ? Theme.alpha(Theme.text, 0.06) : modelData.d === 1 ? Theme.mix(Theme.surface2, Theme.accent, 0.55 - Math.min(0.4, modelData.i * 0.05) + (hov.hovered ? 0.12 : 0)) : Theme.mix(Theme.surface2, Theme.accent2, 0.22 + (hov.hovered ? 0.12 : 0))
                    HoverHandler { id: hov; cursorShape: box.folder ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    TapHandler { onTapped: if (box.folder) win.at = [...win.at, box.modelData.f] }
                    Column {
                        visible: box.width > 60 && box.height > 40; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        Row {
                            spacing: 6; width: parent.width
                            Icon { id: ic; name: box.modelData.rest ? "more_horiz" : box.modelData.d === 1 ? "folder" : "draft"; size: 16; filled: true }
                            Label { width: parent.width - ic.width - 6; text: box.modelData.n; font.weight: Font.DemiBold }
                        }
                        Label { width: parent.width; text: win.size(box.modelData.s); font.pixelSize: Theme.px(box.width > 180 && box.height > 110 ? 20 : 12); opacity: 0.8 }
                    }
                }
            }
            Label { visible: win.here !== null && !win.boxes(win.here, 100, 100).length; anchors.centerIn: parent; text: "Nothing big in here"; color: Theme.subtext }
            Icon { visible: win.tree === null && win.problem === ""; anchors.centerIn: parent; name: "progress_activity"; size: 34; color: Theme.subtext; RotationAnimation on rotation { running: win.tree === null; from: 0; to: 360; loops: Animation.Infinite; duration: 900 } }
        }
        Label { visible: win.info !== null; text: win.path; color: Theme.muted; font.pixelSize: Theme.px(11); elide: Text.ElideMiddle; Layout.fillWidth: true }
    }
}
