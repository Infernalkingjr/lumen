import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A signature you draw once, put on a page of a PDF. The PDF itself isn't changed: a copy is saved next to it
ExtraWindow {
    id: win
    extra: "signpdf"; title: "Sign a PDF"; implicitWidth: 780; implicitHeight: 860
    readonly property string work: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-sign"
    property var pdf: null
    property int page: 1
    property var shown: null         // { picture, ratio }
    property int turns: 0
    property var ink: []             // the signature: lines of points, as wide as 1
    property bool drawing: false
    property string problem: ""
    property string saved: ""
    property string tone: "#14213d"
    property real sx: 0.55
    property real sy: 0.78
    property real sw: 0.3
    Own { id: kept; name: "signature"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j?.strokes)) win.ink = j.strokes.slice(0, 200).filter(s => Array.isArray(s)).map(s => s.filter(p => p?.length === 2 && p.every(v => typeof v === "number" && v >= 0 && v <= 2)).slice(0, 3000)).filter(s => s.length) } }
    readonly property real tall: Math.max(0.05, ...[].concat(...ink).map(p => p[1]))
    Asks { id: ask; file: "round5.py"; property string what
           onSaid: j => {
               if (j.error) { win.problem = j.error; return } win.problem = "";
               if (what === "pages") { win.pdf = j; win.page = 1; win.saved = ""; Qt.callLater(win.show) } else if (what === "page") { win.shown = j; win.turns++ } else if (what === "sign") win.saved = j.saved;
           }
           function go(w, args, give) { if (ask.ask(args, give)) what = w } }
    function open(path) { ask.go("pages", ["pages", path]) }
    function show() { ask.go("page", ["page", pdf.file, String(page), work + "/page"]) }
    function turn(by) { page = Math.max(1, Math.min(pdf.count, page + by)); saved = ""; show() }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", "-m", "700", work])
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", work])
    component Ink: Canvas {
        property var lines: []
        property color tone: "black"
        onLinesChanged: requestPaint()
        onToneChanged: requestPaint()
        onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = tone; c.lineWidth = Math.max(1, width * 0.013); c.lineCap = "round"; c.lineJoin = "round"; for (const l of lines) { c.beginPath(); c.moveTo(l[0][0] * width, l[0][1] * width); for (const p of l) c.lineTo(p[0] * width + 0.01, p[1] * width); c.stroke() } }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead {
            title: win.pdf ? win.pdf.name : "Sign a PDF"; warn: win.problem !== ""; about: win.problem || (win.saved ? "Saved as " + win.saved.split("/").pop() : win.drawing ? "Write your name with the mouse" : !win.pdf ? "Drop one here" : win.ink.length ? "Pull it into place. Scroll for the size" : "Draw your signature first")
            PillButton { icon: "draw"; text: win.drawing ? "Done" : win.ink.length ? "Draw it again" : "Draw it"; primary: win.drawing || !win.ink.length; onClicked: { if (!win.drawing) pad.lines = []; else if (pad.lines.length) { win.ink = pad.fit(); kept.keep({ strokes: win.ink }) } win.drawing = !win.drawing } }
            PillButton { visible: win.saved !== ""; icon: "open_in_new"; text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", win.saved]) }
            PillButton { visible: !!win.shown && win.ink.length > 0 && !win.drawing && !win.saved; icon: "save"; text: "Save a copy"; primary: true; busy: ask.running && ask.what === "sign"
                         onClicked: ask.go("sign", ["sign"], JSON.stringify({ file: win.pdf.file, page: win.page, x: win.sx, y: win.sy, w: win.sw, strokes: win.ink, ink: win.tone })) }
        }
        FileSpot { Layout.fillWidth: true; about: "A PDF, like ~/Downloads/form.pdf"; busy: ask.running; onGiven: p => win.open(p) }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            DropHere { visible: !win.shown && !win.drawing; icon: "picture_as_pdf"; text: "Drop it here" }
            DropArea { anchors.fill: parent; onDropped: d => { const u = d.urls.map(String).find(u => u.startsWith("file://")); if (u) win.open(decodeURIComponent(u.slice(7))) } }
            Rectangle {
                id: paper
                readonly property real ratio: win.shown?.ratio ?? 0.7
                visible: !win.drawing && win.shown !== null; anchors.centerIn: parent; width: Math.min(parent.width, parent.height * ratio); height: width / ratio; color: "white"; clip: true
                Image { anchors.fill: parent; cache: false; asynchronous: true; source: win.shown ? "file://" + win.shown.picture + "?" + win.turns : ""; smooth: true; mipmap: true }
                Rectangle {
                    visible: win.ink.length > 0; x: win.sx * paper.width; y: win.sy * paper.height; width: win.sw * paper.width; height: win.tall * width
                    color: "transparent"; border.width: win.saved ? 0 : 1; border.color: Theme.alpha(Theme.accent, 0.7)
                    Ink { anchors.fill: parent; lines: win.ink; tone: win.tone }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.SizeAllCursor; preventStealing: true
                        property point from
                        onPressed: e => { const p = mapToItem(paper, e.x, e.y); from = Qt.point(p.x / paper.width - win.sx, p.y / paper.height - win.sy) }
                        onPositionChanged: e => { const p = mapToItem(paper, e.x, e.y); win.saved = ""; win.sx = Math.max(0, Math.min(1 - win.sw, p.x / paper.width - from.x)); win.sy = Math.max(0, Math.min(1 - win.sw * win.tall * paper.ratio, p.y / paper.height - from.y)) }
                        onWheel: e => { win.saved = ""; win.sw = Math.max(0.06, Math.min(0.9, win.sw * (e.angleDelta.y > 0 ? 1.07 : 0.93))); win.sx = Math.min(win.sx, 1 - win.sw) }
                    }
                }
            }
            Rectangle {
                visible: win.drawing; anchors.centerIn: parent; width: parent.width; height: width * 0.42; radius: Theme.r(18); color: "white"
                Rectangle { x: parent.width * 0.06; width: parent.width * 0.88; y: parent.height * 0.76; height: 1; color: "#c8ccd4" }
                Ink {
                    id: pad
                    anchors.fill: parent; tone: win.tone
                    // as wide as 1, from its own corner
                    function fit() { const a = [].concat(...lines), x = Math.min(...a.map(p => p[0])), y = Math.min(...a.map(p => p[1])), w = Math.max(0.02, Math.max(...a.map(p => p[0])) - x), m = 0.02; return lines.map(l => l.map(p => [(p[0] - x) / w * (1 - 2 * m) + m, (p[1] - y) / w * (1 - 2 * m) + m].map(v => Math.round(Math.max(0, Math.min(2, v)) * 10000) / 10000))) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.CrossCursor; preventStealing: true
                        function add(e, fresh) { const p = [e.x / width, e.y / width]; pad.lines = fresh ? [...pad.lines, [p]] : [...pad.lines.slice(0, -1), [...pad.lines[pad.lines.length - 1], p]] }
                        onPressed: e => add(e, true)
                        onPositionChanged: e => add(e, false)
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: win.pdf !== null || win.drawing
            Repeater { model: ["#14213d", "#111111", "#1d4ed8"]; Rectangle { required property string modelData; implicitWidth: 26; implicitHeight: 26; radius: Theme.r(13); color: modelData; border.width: win.tone === modelData ? 3 : 1; border.color: win.tone === modelData ? Theme.accent : Theme.alpha(Theme.text, 0.3); MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.tone = parent.modelData; win.saved = "" } } } }
            Item { Layout.fillWidth: true }
            IconButton { visible: (win.pdf?.count ?? 0) > 1; icon: "chevron_left"; onClicked: win.turn(-1) }
            Label { visible: (win.pdf?.count ?? 0) > 1; text: win.page + " of " + win.pdf?.count }
            IconButton { visible: (win.pdf?.count ?? 0) > 1; icon: "chevron_right"; onClicked: win.turn(1) }
            Item { Layout.fillWidth: true }
            PillButton { visible: win.ink.length > 0; icon: "delete"; text: "Forget it"; onClicked: { win.ink = []; kept.keep(({})) } }
        }
    }
}
