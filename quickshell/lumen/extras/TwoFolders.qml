import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "ToolRules.js" as Rules

// Two folders next to each other, and only what isn't the same. It looks inside the files too, and changes nothing
ExtraWindow {
    id: win
    extra: "twofolders"; title: "Two folders"; implicitWidth: 860; implicitHeight: 620
    property var list: null
    property int same: 0
    property int more: 0
    property real at: 0
    property string problem: ""
    property string only: ""         // "" | a | b | diff
    readonly property var shown: (list ?? []).filter(f => !only || f.what === only)
    function n(w) { return (list ?? []).filter(f => f.what === w).length }
    function go() { if (!one.text.trim() || !two.text.trim()) return; work.running = false; list = null; problem = ""; at = 0; only = ""; Qt.callLater(() => { work.command = [LaunchMore.tool, "compare", one.text.trim(), two.text.trim()]; work.running = true }) }
    function open(side, f) { const top = (side === "a" ? one : two).text.trim().replace(/^~/, Lumen.home), p = (top.startsWith("/") ? top : Lumen.home + "/" + top) + "/" + f.name; Quickshell.execDetached(["xdg-open", f.dir ? p : p.slice(0, p.lastIndexOf("/"))]) }
    Process {
        id: work
        stdout: SplitParser { onRead: line => { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.at !== undefined) win.at = j.at; else if (j.error) win.problem = j.error; else { win.same = j.same; win.more = j.more; win.list = j.list } } }
    }
    component Place: Field {
        id: pl
        Layout.fillWidth: true; Layout.preferredWidth: 10; implicitHeight: 42; radius: Theme.r(16); about: "Drop a folder here, or type where it is"
        onEntered: win.go()
        border.width: drop.containsDrag ? 2 : 0; border.color: Theme.accent
        DropArea { id: drop; anchors.fill: parent; onDropped: d => { const u = d.urls.find(u => String(u).startsWith("file://")); if (u) { pl.text = decodeURIComponent(String(u).slice(7)).replace(/\/$/, ""); win.go() } } }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Two folders"; warn: win.problem !== ""
            about: win.problem || (work.running ? "Comparing, " + Math.round(win.at * 100) + "%" : !win.list ? "What's different between them. It only looks" : win.list.length ? win.list.length + win.more + " different, " + win.same + (win.same === 1 ? " file" : " files") + " the same" : "They're the same: " + win.same + (win.same === 1 ? " file" : " files"))
            Repeater { model: [{ v: "a", name: "Only left" }, { v: "diff", name: "Different" }, { v: "b", name: "Only right" }]; PillButton { required property var modelData; visible: win.n(modelData.v) > 0; text: modelData.name + " " + win.n(modelData.v); primary: win.only === modelData.v; onClicked: win.only = win.only === modelData.v ? "" : modelData.v } }
        }
        RowLayout { Layout.fillWidth: true; spacing: 12; Place { id: one; Component.onCompleted: input.forceActiveFocus() } Place { id: two } PillButton { icon: "difference"; text: "Compare"; primary: true; busy: work.running; onClicked: win.go() } }
        ListView {
            id: rows
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 3; boundsBehavior: Flickable.StopAtBounds
            model: win.shown
            delegate: Item {
                id: row
                required property var modelData
                width: ListView.view.width; height: 40
                component Side: Rectangle {
                    id: s
                    property string side
                    readonly property bool there: row.modelData.what === side || row.modelData.what === "diff"
                    readonly property bool newer: row.modelData.newer === side
                    width: (row.width - 6) / 2; height: 40; radius: Theme.r(10)
                    color: !there ? Theme.alpha(Theme.text, 0.02) : Theme.alpha(row.modelData.what === "diff" ? Theme.yellow : Theme.green, hv.hovered ? 0.2 : 0.12)
                    HoverHandler { id: hv; enabled: s.there; cursorShape: Qt.PointingHandCursor }
                    TapHandler { enabled: s.there; onTapped: win.open(s.side, row.modelData) }
                    RowLayout {
                        visible: s.there; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } spacing: 9
                        Icon { name: row.modelData.dir ? "folder" : "draft"; size: 17; color: Theme.subtext }
                        Label { text: row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; Layout.fillWidth: true; font.pixelSize: Theme.px(12) }
                        Label { visible: s.newer; text: "newer"; color: Theme.yellow; font.pixelSize: Theme.px(11) }
                        Label { text: (row.modelData.dir ? row.modelData.files + (row.modelData.files === 1 ? " file, " : " files, ") : "") + Rules.size(s.side === "b" && row.modelData.size2 !== undefined ? row.modelData.size2 : row.modelData.size); color: Theme.subtext; font.pixelSize: Theme.px(11) }
                    }
                }
                Side { side: "a" } Side { side: "b"; x: (row.width + 6) / 2 }
            }
        }
        Label { visible: win.more > 0; text: "And " + win.more + " more"; color: Theme.subtext }
    }
}
