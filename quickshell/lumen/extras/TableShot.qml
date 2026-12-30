import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// A table on the screen as a real one: pick it, look at what was read, and paste it in a spreadsheet
Scope {
    id: root
    property var rows: []
    property bool open: false
    Connections { target: Extras; function onAct(id, what) { if (id === "tableshot" && !reader.running) { root.open = false; reader.running = true } } }
    Process {
        id: reader
        command: [LaunchMore.tool, "table"]
        stdout: StdioCollector { id: said }
        onExited: { let j = null; try { j = JSON.parse(said.text) } catch (e) {} if (j?.no) return; if (!j?.rows?.length) { Action.show("table", j?.error ?? "No words found there"); return } root.rows = j.rows; root.copy("tab"); root.open = true }
    }
    function copy(how) {
        const esc = s => s.replace(/\|/g, "\\|"), r = rows;
        Quickshell.clipboardText = how === "tab" ? r.map(l => l.join("\t")).join("\n") : [r[0], r[0].map(() => "---"), ...r.slice(1)].map(l => "| " + l.map(esc).join(" | ") + " |").join("\n");
    }
    function put(y, x, t) { const r = rows.map(l => l.slice()); r[y][x] = t; rows = r }
    LazyLoader {
        active: root.open
        ExtraWindow {
            id: win
            title: "Table"; implicitWidth: 760; implicitHeight: 520
            onClosed: root.open = false
            readonly property int cols: root.rows[0]?.length ?? 0
            property string how: "tab"
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: root.open = false
                ToolHead {
                    title: root.rows.length + " rows, " + win.cols + (win.cols === 1 ? " column" : " columns"); about: "Copied, so you can paste it in a spreadsheet. If something is wrong, fix it here first"
                    PillButton { icon: "content_copy"; text: "Copy as Markdown"; onClicked: { root.copy("md"); Action.show("content_copy", "Copied") } }
                    PillButton { icon: "table"; text: "Copy"; primary: true; onClicked: { root.copy("tab"); Action.show("content_copy", "Copied") } }
                }
                Flickable {
                    id: fl
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentWidth: Math.max(width, win.cols * 110); contentHeight: cells.height; boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: cells
                        width: fl.contentWidth; spacing: 2
                        Repeater {
                            model: root.rows.length
                            Row {
                                id: line
                                required property int index
                                spacing: 2
                                Repeater {
                                    model: win.cols
                                    Rectangle {
                                        id: cell
                                        required property int index
                                        width: (cells.width - 2 * (win.cols - 1)) / win.cols; height: 34; radius: Theme.r(6); color: Theme.alpha(line.index === 0 ? Theme.accent : Theme.text, line.index === 0 ? 0.16 : 0.05)
                                        TextInput { anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); font.weight: line.index === 0 ? Font.DemiBold : Font.Normal; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                                                    Component.onCompleted: text = root.rows[line.index][cell.index]; onEditingFinished: if (text !== root.rows[line.index]?.[cell.index]) root.put(line.index, cell.index, text) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
