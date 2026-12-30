import QtQuick
import QtQuick.Layouts
import ".."

// The round of studying that runs in one of your chats, or a button to begin one
ColumnLayout {
    id: s
    property real now: Date.now() / 1000
    readonly property var room: Forum.rooms.find(r => r.at > now) ?? null
    readonly property var over: room ? null : Forum.rooms.find(r => r.at > now - 900) ?? null
    readonly property var r: room ?? over
    readonly property int rest: room ? Math.max(0, Math.ceil(room.at - now)) : 0
    readonly property var chats: Forum.chats.filter(c => c.kind !== "all").slice(0, 4)
    property string said: ""
    property bool busy: false
    function act(o) { if (busy) return; busy = true; said = ""; Forum.send(o, a => { if (s) { s.busy = false; s.said = a.error ?? "" } }) }
    spacing: 9
    Timer { interval: 1000; repeat: true; running: s.r !== null && !Desktop.covered && !Sys.locked; triggeredOnStart: true; onTriggered: s.now = Date.now() / 1000 }
    WidgetTitle { icon: "timer"; text: "Study together"; Layout.fillWidth: true }
    Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: !Forum.on ? "Connect the forum first, in Settings" : !Forum.knows("cards2") ? "The forum can't do this yet" : !s.r && !s.chats.length ? "It needs a chat with a friend" : "" }
    ColumnLayout {
        visible: s.r !== null; Layout.fillWidth: true; spacing: 6
        Label { Layout.fillWidth: true; text: s.r?.title ?? ""; font.weight: Font.DemiBold }
        Label { text: s.room ? Math.floor(s.rest / 60) + ":" + String(s.rest % 60).padStart(2, "0") : "Done"; font.pixelSize: 40; font.weight: Font.Bold; font.features: ({ tnum: 1 }) }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 6; radius: Theme.r(3); color: Theme.alpha(Theme.text, 0.12)
            Rectangle { height: parent.height; radius: parent.radius; color: Theme.accent; width: s.r ? parent.width * Math.min(1, Math.max(0, 1 - s.rest / (s.r.minutes * 60))) : 0 }
        }
        Row { spacing: -7; Repeater { model: s.r?.who.slice(0, 8) ?? []; ForumFace { required property string modelData; name: modelData; size: 30 } } }
        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; font.pixelSize: 12; text: (s.r?.who ?? []).join(", ") }
        RowLayout {
            spacing: 7
            PillButton { visible: s.room !== null; text: s.r?.mine ? "Leave" : "Join"; primary: !(s.r?.mine ?? false); enabled: !s.busy; onClicked: s.act({ do: "thing", id: s.r.id, come: s.r.mine ? 0 : 1 }) }
            PillButton { visible: s.over !== null; text: "Another round"; primary: true; enabled: !s.busy; onClicked: s.act({ do: "thing", id: s.r.id, again: 1 }) }
            PillButton { icon: "chat"; onClicked: { Forum.show("chat", s.r.chat); Lumen.panel = "forum" } }
        }
    }
    ColumnLayout {
        visible: !s.r && Forum.knows("cards2") && s.chats.length > 0; Layout.fillWidth: true; spacing: 7
        Label { text: Extras.opt("studyroom", "minutes") + " minutes with"; color: Theme.subtext }
        Flow {
            Layout.fillWidth: true; spacing: 7
            Repeater { model: s.chats; PillButton { required property var modelData; text: modelData.name.slice(0, 22); enabled: !s.busy; onClicked: s.act({ do: "card", id: modelData.id, card: "timer", title: "Studying", minutes: Extras.opt("studyroom", "minutes") }) } }
        }
    }
    Label { visible: s.said !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; text: s.said; color: Theme.red; font.pixelSize: 12 }
}
