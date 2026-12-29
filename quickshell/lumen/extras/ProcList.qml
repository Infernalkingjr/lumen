import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// What's running. Only your own can be ended, never what the desktop itself is made of, and it asks first.
ExtraWindow {
    id: win
    extra: "procs"; title: "What's running"; implicitWidth: 640; implicitHeight: 600
    readonly property string tool: Lumen.home + "/.local/bin/lumen-sys"
    property var all: []
    property string by: "mem"
    property string find: ""
    property var asking: null        // the one that would be ended
    property bool hard: false        // it didn't listen
    property string problem: ""
    readonly property var list: all.filter(p => (find ? p.name.toLowerCase().includes(find) || String(p.pid) === find : p.mine)).sort((a, b) => b[by] - a[by] || a.pid - b.pid).slice(0, 150)
    function size(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : Math.round(n / 1e6) + " MB" }
    Process {
        running: true; command: [win.tool, "procs"]
        // rows stay where they are while it asks about one
        stdout: SplitParser { onRead: line => { if (win.asking) return; try { win.all = JSON.parse(line) } catch (e) {} } }
    }
    Process {
        id: ender
        stdout: StdioCollector { id: said }
        onExited: {
            let j = {}; try { j = JSON.parse(said.text) } catch (e) {}
            if (j.ok) { const p = win.asking; win.all = win.all.filter(x => x.pid !== p?.pid); win.asking = null; win.hard = false; win.problem = "" }
            else if (j.ok === false) win.hard = true;
            else { win.problem = j.error ?? "That didn't work"; win.asking = null }
        }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead {
            title: "What's running"; warn: win.problem !== ""
            about: win.problem || (win.all.length ? win.all.filter(p => p.mine).length + " of yours, " + win.all.filter(p => !p.mine).length + " of the system's. Searching finds both" : "Looking")
            Repeater { model: [{ v: "mem", name: "Memory" }, { v: "cpu", name: "Processor" }]; PillButton { required property var modelData; text: modelData.name; primary: win.by === modelData.v; onClicked: win.by = modelData.v } }
        }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(20); color: Theme.alpha(Theme.text, 0.07)
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                Icon { name: "search"; size: 18; color: Theme.subtext }
                TextInput { id: input; Layout.fillWidth: true; focus: true; clip: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg; onTextChanged: win.find = text.trim().toLowerCase(); Component.onCompleted: forceActiveFocus()
                            Label { visible: !input.text; anchors.fill: parent; text: "A name or number"; color: Theme.muted } }
            }
        }
        ListView {
            id: rows
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: win.list; objectProp: "pid" }
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool sure: win.asking?.pid === modelData.pid
                width: ListView.view.width; height: 40; radius: Theme.r(12); color: sure ? Theme.alpha(Theme.red, 0.14) : Theme.alpha(Theme.text, hov.hovered ? 0.07 : 0)
                HoverHandler { id: hov }
                // how much of the whole, faint behind it
                Rectangle { visible: !row.sure; anchors { left: parent.left; top: parent.top; bottom: parent.bottom } radius: Theme.r(12); color: Theme.alpha(Theme.accent, 0.13); width: parent.width * Math.min(1, row.modelData[win.by] / Math.max(1, win.list[0]?.[win.by] ?? 1)) }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 6 } spacing: 10
                    Label { text: row.sure ? (win.hard ? row.modelData.name + " doesn't stop. Force it?" : "End " + row.modelData.name + "? What isn't saved in it is lost") : row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Label { visible: !row.sure; text: row.modelData.pid; color: Theme.muted; font.pixelSize: Theme.px(11); font.features: { "tnum": 1 } }
                    Label { visible: !row.sure; text: row.modelData.cpu.toFixed(1) + "%"; color: win.by === "cpu" ? Theme.text : Theme.subtext; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 } }
                    Label { visible: !row.sure; text: win.size(row.modelData.mem); color: win.by === "mem" ? Theme.text : Theme.subtext; Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 } }
                    Item { visible: !row.sure; implicitWidth: 62; implicitHeight: 28; PillButton { anchors.fill: parent; visible: hov.hovered && row.modelData.mine && !row.modelData.desk; implicitHeight: 28; text: "End"; onClicked: { win.problem = ""; win.hard = false; win.asking = row.modelData } } }
                    PillButton { visible: row.sure; implicitHeight: 28; text: "No"; onClicked: win.asking = null }
                    PillButton { visible: row.sure; implicitHeight: 28; danger: true; busy: ender.running; text: win.hard ? "Force" : "End it"; onClicked: if (!ender.running) { ender.command = [win.tool, "end", String(row.modelData.pid), String(row.modelData.start), ...(win.hard ? ["force"] : [])]; ender.running = true } }
                }
            }
        }
    }
}
