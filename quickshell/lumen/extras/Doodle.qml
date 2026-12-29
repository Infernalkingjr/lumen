import QtQuick
import QtQuick.Layouts
import ".."

ExtraWindow {
    id: win
    extra: "doodle"; title: "Send a drawing"; implicitWidth: 556; implicitHeight: 580
    property var strokes: []
    property int ink: 0
    property int thick: 2
    property int to: 0
    property string wrong: ""
    property bool busy: false
    property bool sent: false
    readonly property int points: strokes.reduce((n, s) => n + s.length, 0)
    readonly property var chats: Forum.chats.filter(c => c.kind !== "all")
    readonly property bool can: Forum.knows("doodle")
    function send() {
        busy = true; wrong = "";
        Forum.send({ do: "doodle", id: to, data: JSON.stringify(strokes) }, a => { if (!win) return; win.busy = false; if (a.error) win.wrong = a.error; else { win.sent = true; win.strokes = [] } });
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 11
        ForumDrawing {
            id: paper
            Layout.fillWidth: true; Layout.preferredHeight: width * 0.75
            strokes: win.strokes
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.CrossCursor
                function at(m) { return [Math.max(0, Math.min(400, Math.round(m.x / width * 400))), Math.max(0, Math.min(300, Math.round(m.y / height * 300)))] }
                // the forum takes 400 lines and 9000 numbers
                onPressed: m => { win.sent = false; if (win.strokes.length < 400 && win.points < 8900) win.strokes = [...win.strokes, [win.ink, win.thick, ...at(m)]] }
                onPositionChanged: m => {
                    const l = win.strokes[win.strokes.length - 1], p = at(m), n = l?.length;
                    if (!l || win.points > 8900 || Math.hypot(p[0] - l[n - 2], p[1] - l[n - 1]) < 3) return;
                    win.strokes = [...win.strokes.slice(0, -1), [...l, ...p]];
                }
            }
            Label { anchors.centerIn: parent; visible: !win.strokes.length; text: win.sent ? "Sent" : "Draw here"; color: "#8a8d96" }
        }
        RowLayout {
            spacing: 8
            Repeater { model: paper.inks; Rectangle { required property string modelData; required property int index; implicitWidth: 26; implicitHeight: 26; radius: 13; color: modelData; border.width: win.ink === index ? 3 : 0; border.color: Theme.accent; scale: win.ink === index ? 1.12 : 1; TapHandler { onTapped: win.ink = index } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            Item { implicitWidth: 8 }
            Repeater { model: [1, 2, 3]; Rectangle { id: dot; required property int modelData; implicitWidth: 26; implicitHeight: 26; radius: 13; color: Theme.alpha(Theme.text, win.thick === modelData ? 0.2 : 0.06); Rectangle { anchors.centerIn: parent; width: 3 + dot.modelData * 4; height: width; radius: width / 2; color: Theme.text } TapHandler { onTapped: win.thick = dot.modelData } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            Item { Layout.fillWidth: true }
            PillButton { icon: "undo"; enabled: win.strokes.length > 0; onClicked: win.strokes = win.strokes.slice(0, -1) }
            PillButton { icon: "delete"; enabled: win.strokes.length > 0; onClicked: win.strokes = [] }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.wrong ? Theme.red : Theme.subtext; text: win.wrong || (!Forum.on ? "Connect the forum first, in Settings" : !win.can ? "The forum can't do this yet. It comes with its next version" : !win.chats.length ? "Start a chat with somebody first" : "") }
        RowLayout {
            visible: win.can && win.chats.length > 0; spacing: 8; Layout.fillWidth: true
            ListView {
                Layout.fillWidth: true; implicitHeight: 34; orientation: ListView.Horizontal; spacing: 6; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: win.chats
                delegate: PillButton { required property var modelData; text: modelData.name; primary: win.to === modelData.id; onClicked: win.to = modelData.id }
            }
            PillButton { text: "Send"; icon: "send"; primary: true; busy: win.busy; enabled: !win.busy && win.to > 0 && win.strokes.length > 0; onClicked: win.send() }
        }
    }
}
