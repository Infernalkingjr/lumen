import QtQuick
import QtQuick.Layouts
import ".."

ExtraWindow {
    id: win
    extra: "plans"; title: "What Lumen gets next"; implicitWidth: 560; implicitHeight: 600
    property var groups: null
    property string wrong: ""
    readonly property bool can: Forum.knows("plans")
    onCanChanged: load()
    Component.onCompleted: load()
    function load() { if (can) Forum.send({ do: "plans" }, a => { if (!win) return; win.wrong = a.error ?? ""; if (!a.error) win.groups = a.groups }) }
    readonly property var rows: (groups ?? []).reduce((l, g) => l.concat([{ head: g.name }], g.plans.map(p => Object.assign({ open: g.id === "idea" }, p))), [])
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Label { text: "What Lumen gets next"; font.pixelSize: Theme.px(19); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { visible: win.can; text: "Suggest something"; onClicked: { Extras.shut("plans"); Forum.browse("/write?in=ideas") } }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.wrong ? Theme.red : Theme.subtext; text: win.wrong || (!Forum.on ? "Connect the forum first, in Settings" : !win.can ? "The forum can't do this yet. It comes with its next version" : win.groups && !win.rows.length ? "Nothing on the list yet" : "") }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: win.rows
            delegate: Item {
                id: p
                required property var modelData
                readonly property bool head: modelData.head !== undefined
                width: list.width; height: head ? 40 : row.implicitHeight + 20
                Label { visible: p.head; anchors { bottom: parent.bottom; bottomMargin: 5 } text: p.modelData.head ?? ""; color: Theme.subtext; font.weight: Font.DemiBold }
                Rectangle { visible: !p.head; anchors.fill: parent; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.06) }
                RowLayout {
                    id: row
                    visible: !p.head
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 12 }
                    ColumnLayout {
                        spacing: 2; Layout.fillWidth: true
                        Label { text: p.modelData.name ?? ""; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                        Label { visible: text !== ""; text: p.modelData.about ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true; wrapMode: Text.Wrap }
                    }
                    PillButton { visible: (p.modelData.thread ?? 0) > 0; implicitHeight: 30; icon: "chat"; onClicked: { Forum.show("thread", p.modelData.thread); Extras.shut("plans"); Lumen.panel = "forum" } }
                    PillButton { visible: p.modelData.open === true; implicitHeight: 30; icon: "arrow_upward"; text: p.modelData.votes ?? ""; primary: p.modelData.mine === true; onClicked: Forum.send({ do: "planvote", id: p.modelData.id }, a => { if (win) { if (a.error) win.wrong = a.error; else win.load() } }) }
                }
            }
        }
    }
}
