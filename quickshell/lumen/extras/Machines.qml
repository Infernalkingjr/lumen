import QtQuick
import QtQuick.Layouts
import ".."

// Virtual machines: what there is, and a button to start one. Stopping and removing is for their own app
ExtraWindow {
    id: win
    extra: "vms"; title: "Virtual machines"; implicitWidth: 560; implicitHeight: 480
    property var j: null
    property string problem: ""
    property string going: ""
    function start(kind, id) { if (starter.ask(["start", kind, id])) going = id }
    Asks { id: ask; file: "round5.py"; onSaid: j => { win.problem = j.error ?? ""; win.j = j.error ? null : j } }
    Asks { id: starter; file: "round5.py"; onSaid: j => { win.problem = j.error ?? ""; if (j.error) hold.restart(); win.going = ""; look() } }
    Timer { id: hold; interval: 8000; onTriggered: win.look() }
    function look() { if (!hold.running) ask.ask(["machines"]) }
    Timer { interval: 5000; repeat: true; running: true; triggeredOnStart: true; onTriggered: win.look() }
    ColumnLayout {
        anchors.fill: parent; spacing: 8
        ToolHead { title: "Virtual machines"; warn: win.problem !== ""; about: win.problem || (!win.j ? "Looking" : !win.j.here ? "Needs virsh, which comes with libvirt" : !win.j.list.length ? "None yet" : win.j.list.filter(m => m.state === "running").length + " running") }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; model: win.j?.list ?? []; boundsBehavior: Flickable.StopAtBounds
            delegate: PickRow {
                id: row
                required property var modelData
                readonly property bool up: modelData.state === "running"
                width: ListView.view.width; implicitHeight: 54; on: up; icon: "computer"; title: modelData.name
                about: (up ? "Running" : modelData.state === "shut off" ? "Off" : modelData.state.charAt(0).toUpperCase() + modelData.state.slice(1)) + (modelData.kind === "system" ? ", for everyone here" : "")
                PillButton { visible: row.modelData.state === "shut off"; icon: "play_arrow"; text: "Start"; busy: win.going === row.modelData.id; onClicked: win.start(row.modelData.kind, row.modelData.id) }
            }
        }
    }
}
