import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "ToolRules.js" as Rules

// Downloads nobody touched for a long time: once a week it asks, you look, and what you tick goes to the trash
Scope {
    id: root
    property var list: []            // { path, name, dir, size, at }
    property var ticked: []
    property bool open: false
    property bool asked: false       // somebody wants to see it now
    property double last: 0          // when it asked
    readonly property real sum: list.reduce((s, f) => s + f.size, 0)
    Kept { id: file; name: "old-downloads"; onRead: j => root.last = Number(JSON.parse(j)?.at) || 0 }
    Connections { target: Extras; function onAct(id, what) { if (id === "olddown") root.look(true) } }
    // not in the first minute, and then every six hours whether a week is over
    Timer { interval: 60000; running: true; onTriggered: root.maybe() }
    Timer { interval: 6 * 3600000; repeat: true; running: true; onTriggered: root.maybe() }
    function maybe() { if (file.ready && Date.now() - last > 7 * 86400000 && !Sys.locked) look(false) }
    function look(now) { if (finder.running) return; asked = now; finder.running = true }
    Process {
        id: finder
        command: [LaunchMore.tool, "old", String(Extras.opt("olddown", "days"))]
        stdout: StdioCollector { id: said }
        onExited: {
            let j = null; try { j = JSON.parse(said.text) } catch (e) {}
            root.list = j?.list ?? []; root.ticked = [];
            if (root.asked) { if (root.list.length) root.open = true; else Action.show("download_done", "No old downloads"); return }
            root.last = Date.now(); file.keep({ at: root.last });
            if (root.list.length) Notifs.note({ app: "Downloads", key: "olddown", asks: true, icon: "auto_delete", title: root.list.length === 1 ? "One old download" : root.list.length + " old downloads", text: "Nobody touched " + (root.list.length === 1 ? "it" : "them") + " for " + Extras.opt("olddown", "days") + " days. Together " + Rules.size(root.sum), seconds: 20, actions: [{ label: "Look at them", run: () => root.open = true }] });
        }
    }
    Process {
        id: bin
        property string give
        command: [LaunchMore.tool, "bin"]; stdinEnabled: true; onStarted: { write(give); stdinEnabled = false }
        stdout: StdioCollector { id: out }
        onExited: { stdinEnabled = true; let j = null; try { j = JSON.parse(out.text) } catch (e) {} Action.show(j?.ok ? "delete" : "block", j?.ok ? j.gone + " in the trash" + (j.kept ? ", " + j.kept + " changed and stayed" : "") : j?.error ?? "That didn't work"); root.open = false }
    }
    LazyLoader {
        active: root.open
        ExtraWindow {
            title: "Old downloads"; implicitWidth: 620; implicitHeight: 560
            onClosed: root.open = false
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: root.open = false
                ToolHead {
                    title: "Old downloads"; about: "Tick what can go. It goes to the trash, so you can still get it back"
                    PillButton { text: root.ticked.length === root.list.length ? "None" : "All"; onClicked: root.ticked = root.ticked.length === root.list.length ? [] : root.list.map(f => f.path) }
                    PillButton { icon: "delete"; danger: true; busy: bin.running; enabled: root.ticked.length > 0; text: root.ticked.length ? "Trash " + root.ticked.length + ", " + Rules.size(root.list.filter(f => root.ticked.includes(f.path)).reduce((s, f) => s + f.size, 0)) : "Trash"
                                 onClicked: if (!bin.running) { bin.give = JSON.stringify(root.list.filter(f => root.ticked.includes(f.path)).map(f => ({ path: f.path, at: f.at }))); bin.running = true } }
                }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                    model: root.list
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool on: root.ticked.includes(modelData.path)
                        width: ListView.view.width; height: 46; radius: Theme.r(14); color: on ? Theme.alpha(Theme.accent, 0.16) : Theme.alpha(Theme.text, hv.hovered ? 0.08 : 0.04)
                        HoverHandler { id: hv; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.ticked = row.on ? root.ticked.filter(p => p !== row.modelData.path) : [...root.ticked, row.modelData.path] }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 16 } spacing: 12
                            Icon { name: row.on ? "check_circle" : "circle"; filled: row.on; size: 20; color: row.on ? Theme.accent : Theme.muted }
                            Icon { name: row.modelData.dir ? "folder" : "draft"; size: 19; color: Theme.subtext }
                            Label { text: row.modelData.name; textFormat: Text.PlainText; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideMiddle }
                            Label { text: Rules.ago(row.modelData.at * 1000, Date.now()); color: Theme.subtext; font.pixelSize: Theme.px(12) }
                            Label { text: Rules.size(row.modelData.size); font.pixelSize: Theme.px(12); Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 } }
                        }
                    }
                }
            }
        }
    }
}
