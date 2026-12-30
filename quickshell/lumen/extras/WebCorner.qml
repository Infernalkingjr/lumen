import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A piece of a web page on the wallpaper, as a picture that's taken again now and then. The page is opened by a Chromium with nothing of yours in it
ColumnLayout {
    id: w
    readonly property string url: { const u = Extras.opt("webcorner", "url").trim(); return !u ? "" : /^https?:\/\//.test(u) ? u : "https://" + u }
    readonly property string file: Quickshell.env("HOME") + "/.cache/lumen/page/corner.png"
    readonly property var box: { const p = Extras.opt("webcorner", "box").split(" ").map(Number); return p.length === 4 && p.every(n => isFinite(n) && n >= 0) && p[2] >= 20 && p[3] >= 20 ? Qt.rect(p[0], p[1], p[2], p[3]) : Qt.rect(0, 0, 640, 400) }
    readonly property bool live: !Desktop.covered && !Sys.locked && url !== ""
    property string problem: ""
    property int n: 0
    property real at: 0
    property bool picking: false
    spacing: 8
    onUrlChanged: { at = 0; n = 0; problem = ""; soon.restart() }
    Timer { id: soon; interval: 800; onTriggered: if (w.live) { w.at = Date.now(); if (!ask.ask(["page", w.url, w.file])) restart() } }
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: w.live && !LowPower.on; onTriggered: if (Date.now() - w.at > Extras.opt("webcorner", "every") * 60000) soon.restart() }
    Asks { id: ask; onSaid: j => { w.problem = j.error ?? ""; if (j.file) w.n++ } }
    RowLayout {
        WidgetTitle { icon: "language"; text: w.url ? w.url.replace(/^https?:\/\/(www\.)?/, "").split("/")[0] : "Web page"; Layout.fillWidth: true }
        Icon { visible: w.n > 0; name: "crop"; size: 16; color: Theme.subtext; TapHandler { onTapped: w.picking = true } HoverHandler { cursorShape: Qt.PointingHandCursor } }
    }
    Label { visible: text !== ""; text: !w.url ? "Type an address in Settings, Extras, Widgets" : w.n ? w.problem : w.problem || "Opening it"; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true }
    Image { visible: w.n > 0; Layout.fillWidth: true; Layout.preferredHeight: Math.min(420, width * w.box.height / w.box.width); source: w.n ? "file://" + w.file + "?" + w.n : ""; sourceClipRect: w.box; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; cache: false; asynchronous: true
            TapHandler { onTapped: Quickshell.execDetached(["xdg-open", w.url]) } }
    LazyLoader {
        active: w.picking
        ExtraWindow {
            id: win
            title: "Which part?"; implicitWidth: 700; implicitHeight: 780
            onClosed: w.picking = false
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: w.picking = false
                ToolHead { title: "Which part?"; about: "Drag over the part you want to see" }
                Flickable {
                    id: fl
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: pic.height; interactive: false
                    WheelHandler { onWheel: e => fl.contentY = Math.max(0, Math.min(fl.contentHeight - fl.height, fl.contentY - e.angleDelta.y)) }
                    Image {
                        id: pic
                        width: fl.width; source: "file://" + w.file + "?" + w.n; fillMode: Image.PreserveAspectFit; cache: false
                        readonly property real k: 1280 / width
                        Rectangle { id: r; visible: width > 2; color: Theme.alpha(Theme.accent, 0.25); border.width: 2; border.color: Theme.accent }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.CrossCursor
                            property point from
                            onPressed: e => { from = Qt.point(e.x, e.y); r.width = 0 }
                            onPositionChanged: e => { const x = Math.max(0, Math.min(width, e.x)), y = Math.max(0, Math.min(height, e.y)); r.x = Math.min(x, from.x); r.y = Math.min(y, from.y); r.width = Math.abs(x - from.x); r.height = Math.abs(y - from.y) }
                            onReleased: if (r.width > 12 && r.height > 12) { Extras.set("webcorner", "box", [r.x, r.y, r.width, r.height].map(n => Math.round(n * pic.k)).join(" ")); w.picking = false }
                        }
                    }
                }
            }
        }
    }
}
