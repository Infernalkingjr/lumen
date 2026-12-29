import QtQuick
import QtQuick.Layouts

// A new card for the open chat.
Rectangle {
    id: a
    property string kind: "poll"
    property int days: 1                 // from today
    property string wrong: ""
    property bool busy: false
    signal done()
    readonly property bool dated: kind === "date" || kind === "event"
    readonly property date day: { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate() + days) }
    implicitHeight: col.implicitHeight + 24; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.07)
    Component.onCompleted: name.forceActiveFocus()
    function send() {
        const o = { do: "card", id: Forum.at.id, card: kind, title: name.text };
        if (dated) {
            const t = /^([01]?\d|2[0-3])[:.]?([0-5]\d)$/.exec(hour.text.trim());
            if (kind === "event" && !t) { wrong = "Write the time like 18:30"; return }
            o.at = kind === "date" ? Date.UTC(day.getFullYear(), day.getMonth(), day.getDate()) / 1000 : Math.round(new Date(day.getFullYear(), day.getMonth(), day.getDate(), Number(t[1]), Number(t[2])).getTime() / 1000);
        } else o.lines = lines.text;
        busy = true; wrong = "";
        Forum.send(o, r => { if (!a) return; a.busy = false; if (r.error) a.wrong = r.error; else { Forum.load(); a.done() } });
    }
    component Field: Rectangle {
        property alias text: inp.text
        property string hint
        signal enter()
        function forceActiveFocus() { inp.forceActiveFocus() }
        implicitHeight: 34; radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.07)
        TextInput {
            id: inp
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 120; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            Keys.onReturnPressed: parent.enter(); Keys.onEscapePressed: a.done()
            Label { anchors.fill: parent; visible: !inp.text; text: parent.parent.hint; color: Theme.muted }
        }
    }
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 8
        RowLayout {
            spacing: 6
            Repeater { model: [["poll", "Poll"], ["list", "List"], ["date", "Countdown"], ["event", "Event"]]; PillButton { required property var modelData; implicitHeight: 29; text: modelData[1]; primary: a.kind === modelData[0]; onClicked: { a.kind = modelData[0]; a.wrong = "" } } }
        }
        Field { id: name; Layout.fillWidth: true; hint: a.kind === "poll" ? "Question" : a.kind === "list" ? "What it's for" : a.kind === "date" ? "Until what" : "What's happening"; onEnter: if (a.dated) a.send(); else lines.forceActiveFocus() }
        Rectangle {
            visible: !a.dated; Layout.fillWidth: true; implicitHeight: Math.min(150, Math.max(66, lines.contentHeight + 18)); radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.07); clip: true
            TextEdit {
                id: lines
                anchors { fill: parent; margins: 9; leftMargin: 12; rightMargin: 12 }
                textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                Keys.onEscapePressed: a.done()
                Label { visible: !lines.text; text: a.kind === "poll" ? "One answer on each line" : "One thing on each line"; color: Theme.muted }
            }
        }
        RowLayout {
            visible: a.dated; spacing: 6
            PillButton { implicitHeight: 32; icon: "chevron_left"; enabled: a.days > 0; onClicked: a.days-- }
            Label { text: a.days === 0 ? "Today" : Qt.formatDate(a.day, "ddd d MMM yyyy"); font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; Layout.preferredWidth: Theme.px(130) }
            PillButton { implicitHeight: 32; icon: "chevron_right"; onClicked: a.days++ }
            PillButton { implicitHeight: 32; text: "+ 7"; onClicked: a.days += 7 }
            Field { id: hour; visible: a.kind === "event"; implicitWidth: 86; hint: "18:30"; onEnter: a.send() }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; text: a.wrong; color: Theme.red; font.pixelSize: Theme.px(12) }
        RowLayout { spacing: 6; PillButton { text: "Send"; primary: true; busy: a.busy; enabled: !a.busy && name.text.trim() !== ""; onClicked: a.send() } PillButton { text: "Cancel"; onClicked: a.done() } }
    }
}
