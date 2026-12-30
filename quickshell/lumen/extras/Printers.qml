import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// The printers, and what's waiting for them
ExtraWindow {
    id: win
    extra: "printers"; title: "Printers"; implicitWidth: 560; implicitHeight: 460
    property var j: null
    property string problem: ""
    Asks { id: ask; onSaid: j => { win.problem = j.error ?? ""; win.j = j.error ? null : j } }
    Timer { interval: 4000; repeat: true; running: true; triggeredOnStart: true; onTriggered: ask.ask(["printers"]) }
    function run(args) { Quickshell.execDetached(args); again.restart() }
    Timer { id: again; interval: 500; onTriggered: if (!ask.ask(["printers"])) restart() }
    component Row: Rectangle { default property alias inside: r.data; Layout.fillWidth: true; implicitHeight: 52; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.05); RowLayout { id: r; anchors { fill: parent; leftMargin: 14; rightMargin: 10 } spacing: 12 } }
    ColumnLayout {
        anchors.fill: parent; spacing: 8
        ToolHead {
            title: "Printers"; warn: win.problem !== ""; about: win.problem || (!win.j ? "Looking" : !win.j.list.length ? "None is set up" : win.j.jobs.length ? win.j.jobs.length + " waiting" : "Nothing is waiting")
            PillButton { visible: !win.problem; icon: "open_in_new"; text: "Add or change"; onClicked: { Extras.shut("printers"); Quickshell.execDetached(["xdg-open", "http://localhost:631/admin"]) } }
        }
        Repeater {
            model: win.j?.list ?? []
            Row {
                id: p
                required property var modelData
                Icon { name: "print"; size: 22; color: p.modelData.state === "Switched off" ? Theme.muted : Theme.accent }
                ColumnLayout { spacing: 0; Layout.fillWidth: true; Label { text: p.modelData.name.replace(/_/g, " "); font.weight: Font.DemiBold; Layout.fillWidth: true } Label { text: p.modelData.state; color: Theme.subtext; font.pixelSize: Theme.px(12) } }
                PillButton { text: p.modelData.main ? "Used first" : "Use first"; primary: p.modelData.main; onClicked: if (!p.modelData.main) win.run(["lpoptions", "-d", p.modelData.name]) }
            }
        }
        Repeater {
            model: (win.j?.jobs ?? []).slice(0, 5)
            Row {
                id: job
                required property var modelData
                Icon { name: "description"; size: 20; color: Theme.subtext }
                Label { text: "Number " + job.modelData.id.split("-").pop() + " on " + job.modelData.id.replace(/-\d+$/, "").replace(/_/g, " "); Layout.fillWidth: true }
                PillButton { icon: "close"; text: "Cancel"; onClicked: win.run(["cancel", job.modelData.id]) }
            }
        }
        Item { Layout.fillHeight: true }
    }
}
