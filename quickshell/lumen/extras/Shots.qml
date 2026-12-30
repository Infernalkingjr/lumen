import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import ".."
import "ToolRules.js" as Rules

// Your screenshots, found by the words in them. Two of them can be laid over each other, and one can become text.
// The words are read here by tesseract, the first time while this is open, and kept in ~/.cache/lumen/shots.json, for you only
ExtraWindow {
    id: win
    extra: "shotsearch"; title: "Screenshots"; implicitWidth: 860; implicitHeight: 640
    property var all: []             // { path, name, at, text }
    property bool looked: false
    property int left: 0
    property string find: ""
    property var picked: []          // paths, two at most
    property string page: ""         // "" | compare | text
    property string words: ""
    readonly property var list: { const w = find.split(/\s+/).filter(x => x); return all.filter(s => w.every(x => (s.name + " " + (s.text ?? "") + " " + Qt.formatDate(new Date(s.at * 1000), "d MMMM yyyy dddd")).toLowerCase().includes(x))) }
    function url(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function pick(p) { picked = picked.includes(p) ? picked.filter(x => x !== p) : [...picked, p].slice(-2) }
    Process {
        id: reader
        running: true; command: [LaunchMore.tool, "shots"]
        stdout: SplitParser { onRead: line => { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.list) { win.all = j.list; win.looked = true; win.left = j.list.filter(s => s.text === null).length } else if (j.path) { win.left = j.left; win.fresh[j.path] = j.text; some.restart() } } }
        onExited: { win.left = 0; some.triggered() }
    }
    property var fresh: ({})
    Timer { id: some; interval: 700; onTriggered: { const f = win.fresh; win.fresh = {}; if (Object.keys(f).length) win.all = win.all.map(s => s.path in f ? Object.assign({}, s, { text: f[s.path] }) : s) } }       // not a new list for each one
    Process { id: one; command: [LaunchMore.tool, "read", win.picked[0] ?? ""]; stdout: StdioCollector { onStreamFinished: { let j = null; try { j = JSON.parse(text) } catch (e) {} win.words = j?.text || ""; win.page = "text" } } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: win.page === "compare" ? "Two screenshots" : win.page === "text" ? "The words in it" : "Screenshots"
            about: win.page === "compare" ? "Move the mouse over them" : win.page === "text" ? (win.words ? "Read here. Letters can be wrong, and you can fix them first" : "No words found in it") : !win.looked ? "Looking" : win.left ? win.all.length + ". Reading the words in " + win.left + " more" : win.all.length + ", found by the words in them or the day"
            PillButton { visible: win.page !== ""; icon: "arrow_back"; text: "Back"; onClicked: win.page = "" }
            PillButton { visible: win.page === "" && win.picked.length === 2; icon: "compare"; text: "Compare"; primary: true; onClicked: win.page = "compare" }
            PillButton { visible: win.page === "" && win.picked.length === 1; icon: "content_copy"; text: "Copy"; onClicked: { Quickshell.execDetached(["sh", "-c", 'magick "$1" png:- | wl-copy -t image/png', "sh", win.picked[0]]); Action.show("content_copy", "Copied") } }
            PillButton { visible: win.page === "" && win.picked.length === 1; icon: "document_scanner"; text: "To text"; busy: one.running; onClicked: one.running = true }
            PillButton { visible: win.page === "" && win.picked.length === 1; icon: "open_in_new"; text: "Open"; primary: true; onClicked: Quickshell.execDetached(["xdg-open", win.picked[0]]) }
        }
        Field { visible: win.page === ""; Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(20); about: "Words in the picture, or a day"; onEdited: t => win.find = t.trim().toLowerCase(); Component.onCompleted: input.forceActiveFocus() }
        GridView {
            id: grid
            visible: win.page === ""; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; cellWidth: Math.floor(width / 4); cellHeight: 152; boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: win.list; objectProp: "path" }
            delegate: Item {
                id: cell
                required property var modelData
                readonly property int at: win.picked.indexOf(modelData.path)
                width: grid.cellWidth; height: grid.cellHeight
                ClippingRectangle {
                    anchors { fill: parent; rightMargin: 10; bottomMargin: 34 } radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.06)
                    Image { anchors.fill: parent; source: win.url(cell.modelData.path); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 420; verticalAlignment: Image.AlignTop }
                }
                Rectangle { anchors { fill: parent; rightMargin: 10; bottomMargin: 34 } radius: Theme.r(14); color: hv.hovered ? Theme.alpha(Theme.text, 0.08) : "transparent"; border.width: cell.at >= 0 ? 3 : 0; border.color: Theme.accent }
                Label { anchors { left: parent.left; right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 12 } text: Rules.ago(cell.modelData.at * 1000, Date.now()).replace(/^./, c => c.toUpperCase()) + ", " + Theme.time(new Date(cell.modelData.at * 1000)); font.pixelSize: Theme.px(11); color: cell.at >= 0 ? Theme.accent : Theme.subtext }
                HoverHandler { id: hv; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: win.pick(cell.modelData.path); onDoubleTapped: Quickshell.execDetached(["xdg-open", cell.modelData.path]) }
            }
        }
        Label { visible: win.page === "" && win.looked && !win.list.length; Layout.fillWidth: true; Layout.bottomMargin: 230; horizontalAlignment: Text.AlignHCenter; text: win.all.length ? "Nothing with those words" : "No screenshots yet"; color: Theme.muted }
        // one over the other, with an edge that follows the mouse
        Item {
            id: two
            visible: win.page === "compare"; Layout.fillWidth: true; Layout.fillHeight: true
            readonly property real edge: cm.point.position.x > 0 ? Math.max(0, Math.min(width, cm.point.position.x)) : width / 2
            HoverHandler { id: cm }
            component Pic: Image { width: two.width; height: two.height; fillMode: Image.PreserveAspectFit; asynchronous: true; source: win.page === "compare" && index in win.picked ? win.url(win.picked[index]) : ""; property int index }
            Pic { index: 1 }
            Item { width: two.edge; height: parent.height; clip: true; Rectangle { width: two.width; height: two.height; color: Theme.bg } Pic { index: 0 } }
            Rectangle { x: two.edge - 1; width: 2; height: parent.height; color: Theme.accent }
            component Tag: Rectangle { property alias text: tt.text; width: tt.implicitWidth + 20; height: 26; radius: Theme.r(13); color: Theme.alpha(Theme.ground, 0.9); Label { id: tt; anchors.centerIn: parent; font.pixelSize: Theme.px(11) } }
            function when(i) { const s = win.all.find(s => s.path === win.picked[i]); return s ? Qt.formatDate(new Date(s.at * 1000), "d MMM") + ", " + Theme.time(new Date(s.at * 1000)) : "" }
            Tag { x: 10; y: 10; visible: two.edge > width + 20; text: two.when(0) }
            Tag { x: two.width - width - 10; y: 10; visible: two.edge < two.width - width - 20; text: two.when(1) }
        }
        Loader { active: win.page === "text"; visible: active; Layout.fillWidth: true; Layout.fillHeight: true
                 sourceComponent: ReadIt { text: win.words; kinds: [{ id: "english", name: "Fix the typos", icon: "spellcheck" }, { id: "sum", name: "Sum it up", icon: "short_text" }] } }
    }
}
