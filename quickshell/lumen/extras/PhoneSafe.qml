import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Folders that are encrypted here, and open with a yes on the phone. The key is only on the phone, and a code opens them without it
ExtraWindow {
    id: win
    extra: "phonesafe"; title: "Locked folders"; implicitWidth: 560; implicitHeight: 480
    property var j: null
    property string problem: ""
    property string going: ""
    property string code: ""         // shown once, never written down
    property string coded: ""        // the folder a code is being typed for
    function act(what, name, give) { if (doing.running) return; problem = ""; going = name; doing.what = what; doing.ask(["safe", ...(what === "new" ? [doing.to] : []), what, name].filter(Boolean), give) }
    Component.onCompleted: Phone.check()
    PhoneDo { id: look; onSaid: j => { if (j.error) win.problem = j.error; else win.j = j } }
    PhoneDo { id: doing; property string what: ""; onSaid: j => { win.going = ""; win.problem = j.error ?? ""; if (!j.error) { if (what === "new") { win.code = j.code ?? ""; name.text = "" } if (what === "code") win.coded = "" } look.ask(["safe"]) } }
    Timer { interval: 5000; repeat: true; running: !Sys.locked && !doing.running; triggeredOnStart: true; onTriggered: look.ask(["safe"]) }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead { title: "Locked folders"; warn: win.problem !== "" || win.j?.ready === false; about: win.problem || (win.going ? "Say yes on the phone" : win.j?.ready === false ? "Needs gocryptfs" : "They close when this computer locks, or after half an hour") }
        Rectangle {
            visible: win.code !== ""; Layout.fillWidth: true; implicitHeight: shown.implicitHeight + 28; radius: Theme.r(16); color: Theme.alpha(Theme.accent, 0.14)
            ColumnLayout {
                id: shown
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 } spacing: 8
                Label { text: "Write this down. It opens the folder if the phone is gone, and it's only shown now."; wrapMode: Text.Wrap; Layout.fillWidth: true }
                Label { text: win.code; font.family: Theme.mono; font.pixelSize: Theme.px(15); wrapMode: Text.WrapAnywhere; Layout.fillWidth: true }
                PillButton { text: "I have it"; primary: true; onClicked: win.code = "" }
            }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; model: win.j?.folders ?? []; boundsBehavior: Flickable.StopAtBounds
            delegate: PickRow {
                id: row
                required property var modelData
                width: ListView.view.width; implicitHeight: 54; on: modelData.open; busy: win.going === modelData.name; icon: modelData.open ? "folder_open" : "lock"; title: modelData.name
                about: modelData.open ? "Open" : modelData.phone ? "Opens with " + modelData.phone : "Its phone isn't paired any more"
                onClicked: if (modelData.open) Quickshell.execDetached(["xdg-open", modelData.path])
                PillButton { visible: !row.modelData.open; text: "Code"; onClicked: win.coded = win.coded === row.modelData.name ? "" : row.modelData.name }
                PillButton { text: row.modelData.open ? "Close" : "Open"; primary: !row.modelData.open; onClicked: win.act(row.modelData.open ? "close" : "open", row.modelData.name) }
            }
        }
        Entry { id: codeline; visible: win.coded !== ""; Layout.fillWidth: true; mono: true; most: 80; input.echoMode: TextInput.Password; hint: "The code of " + win.coded; onVisibleChanged: { text = ""; if (visible) input.forceActiveFocus() } onEnter: t => { win.act("code", win.coded, t); text = "" } }
        RowLayout {
            visible: win.coded === ""; spacing: 8; enabled: win.j?.ready === true && Phone.known; opacity: enabled ? 1 : 0.5
            Entry { id: name; Layout.fillWidth: true; most: 40; hint: "A new one: its name"; onEnter: t => { if (t.trim()) win.act("new", t.trim()) } }
            PillButton { icon: "add"; text: "Make it"; enabled: name.text.trim() !== ""; onClicked: win.act("new", name.text.trim()) }
        }
    }
}
