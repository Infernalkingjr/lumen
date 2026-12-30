import QtQuick
import QtQuick.Layouts

// Your status on the forum: one click for a ready one, or your own words
ColumnLayout {
    id: st
    property string said: ""
    property int hours: 0
    signal done()
    spacing: 10
    function set(s) { Forum.send({ do: "me", status: s, hours: hours }, a => { if (!st) return; said = a.error ?? ""; if (a.error) return; Forum.mine = Object.assign({}, Forum.mine, { status: s, until: hours && s ? Math.floor(Date.now() / 1000) + hours * 3600 : 0 }); done() }) }
    Flow {
        Layout.fillWidth: true; spacing: 6
        Repeater { model: Forum.statuses; PillButton { required property string modelData; implicitHeight: 30; text: modelData; primary: Forum.mine.status === modelData; onClicked: st.set(primary ? "" : modelData) } }
        PillButton { visible: !!Forum.mine.status; implicitHeight: 30; icon: "close"; text: "Clear"; onClicked: st.set("") }
    }
    Rectangle {
        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
        TextInput {
            id: own
            anchors { fill: parent; leftMargin: 13; rightMargin: 13 }
            focus: true; verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 40; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            text: Forum.mine.status ?? ""
            Keys.onReturnPressed: st.set(text.trim())
            Label { anchors.fill: parent; visible: !own.text; text: "Or in your own words, then Enter"; color: Theme.muted }
        }
    }
    Flow {
        Layout.fillWidth: true; spacing: 6
        Repeater { model: [[0, "Until I change it"], [1, "1 hour"], [2, "2 hours"], [4, "4 hours"], [8, "8 hours"], [24, "A day"]]; PillButton { required property var modelData; implicitHeight: 27; text: modelData[1]; primary: st.hours === modelData[0]; onClicked: { st.hours = modelData[0]; if (Forum.mine.status) st.set(Forum.mine.status) } } }
    }
    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: st.said || "Everyone on the forum can see it"; color: st.said ? Theme.red : Theme.subtext; font.pixelSize: Theme.px(11) }
}
