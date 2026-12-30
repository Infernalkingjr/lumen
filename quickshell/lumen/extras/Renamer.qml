import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Names for the files of a folder, made from what's in them: the first line, a song's tags, when a photo was taken. You see every name first
ExtraWindow {
    id: win
    extra: "renamer"; title: "Rename by what's inside"; implicitWidth: 760; implicitHeight: 600
    property var plan: null          // { folder, list: [{ from, to, key }], same, more }
    property var off: ({})
    property string say: ""
    property bool warn: false
    property bool undoes: false
    readonly property var picked: (plan?.list ?? []).filter(x => !off[x.from])
    function look() { say = ""; warn = false; off = {}; plan = null; asker.ask(["names", folder.text.trim()]) }
    Component.onCompleted: { folder.text = Extras.opt("renamer", "folder"); folder.input.forceActiveFocus() }
    Asks { id: asker; onSaid: j => { win.warn = !!j.error; if (j.error) win.say = j.error; else win.plan = j } }
    Asks { id: doer; onSaid: j => { win.warn = !!j.error; win.undoes = !j.error && command[4] === "rename" && j.done > 0; win.say = j.error ?? (command[4] === "rename" ? j.done + " renamed" : j.done + " have their old name again") + (j.left ? ". " + j.left + " were left alone, they changed in between" : ""); win.plan = null } }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Rename by what's inside"; warn: win.warn
            about: win.say || (asker.running ? "Reading the files. Pictures take a moment" : win.plan ? (win.plan.list.length ? "Click one to leave it out. Nothing is renamed yet" : "All " + win.plan.same + " are fine, or there's nothing in them to name them after") + (win.plan.more ? ". Only the first 200" : "") : "Read on this computer. No AI, and nothing is sent")
            PillButton { visible: win.undoes; icon: "undo"; text: "Undo"; onClicked: doer.ask(["unrename"]) }
            PillButton { visible: win.picked.length > 0; icon: "drive_file_rename_outline"; text: "Rename " + win.picked.length; primary: true; busy: doer.running; onClicked: doer.ask(["rename"], JSON.stringify({ folder: win.plan.folder, list: win.picked })) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Entry { id: folder; Layout.fillWidth: true; hint: "A folder, like ~/Downloads"; most: 1000; onEnter: win.look() }
            PillButton { text: "Look"; icon: "search"; busy: asker.running; enabled: folder.text.trim() !== ""; onClicked: win.look() }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 3; model: win.plan?.list ?? []; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool out: win.off[modelData.from] === true
                width: ListView.view.width; height: 38; radius: Theme.r(12); color: Theme.alpha(Theme.text, over.containsMouse ? 0.09 : 0.05); opacity: out ? 0.45 : 1
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 } spacing: 10
                    Label { text: row.modelData.from; color: Theme.subtext; elide: Text.ElideMiddle; Layout.fillWidth: true; Layout.preferredWidth: 2 }
                    Icon { name: row.out ? "block" : "arrow_forward"; size: 15; color: Theme.muted }
                    Label { text: row.out ? "stays" : row.modelData.to; elide: Text.ElideMiddle; Layout.fillWidth: true; Layout.preferredWidth: 3 }
                }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.off = Object.assign({}, win.off, { [row.modelData.from]: !row.out }) }
            }
        }
    }
}
