import QtQuick
import QtQuick.Effects
import ".."

// Sticky notes: a small pile. The dots under the note are the others, the plus is a new one
Item {
    id: s
    signal typing(bool on)
    readonly property var papers: ["#f7d774", "#f4a9a0", "#a9d6a0", "#9fcbe8", "#cdb5e8"]
    property var notes: [{ text: "", paper: 0 }]
    property int at: 0
    readonly property var note: notes[at] ?? notes[0]
    implicitWidth: 240; implicitHeight: 250
    function change(o) { notes = notes.map((n, i) => i === at ? Object.assign({}, n, o) : n); kept.keep(notes) }
    function show(i) { at = i; field.text = notes[i].text }
    Kept { id: kept; name: "notes"; onRead: t => { const j = JSON.parse(t); const l = Array.isArray(j) ? j.filter(n => typeof n?.text === "string").slice(0, 12).map(n => ({ text: n.text.slice(0, 2000), paper: s.papers[n.paper] ? n.paper : 0 })) : []; if (l.length) { s.notes = l; s.show(0) } } }
    // the pile under it
    Rectangle { visible: s.notes.length > 1; x: 5; y: 6; width: 230; height: 216; rotation: 1.6; color: Qt.darker(s.papers[s.notes[(s.at + 1) % s.notes.length].paper], 1.12); antialiasing: true }
    Rectangle {
        id: paper
        x: 4; y: 4; width: 230; height: 216; rotation: -0.8; antialiasing: true
        gradient: Gradient { GradientStop { position: 0; color: Qt.darker(s.papers[s.note.paper], 1.07) } GradientStop { position: 0.13; color: s.papers[s.note.paper] } GradientStop { position: 1; color: Qt.lighter(s.papers[s.note.paper], 1.05) } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.35; shadowBlur: 0.7; shadowVerticalOffset: 5; shadowHorizontalOffset: 1 }
        HoverHandler { id: over; cursorShape: Qt.IBeamCursor }
        Flickable {
            id: view
            anchors { fill: parent; leftMargin: 16; rightMargin: 14; topMargin: 32; bottomMargin: 12 }
            contentHeight: Math.max(height, field.implicitHeight); clip: true; interactive: contentHeight > height
            TextEdit {
                id: field
                width: view.width; height: view.contentHeight
                color: "#2c2618"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Medium; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                selectionColor: "#553a2c10"; selectedTextColor: "#2c2618"
                onTextChanged: { if (length > 2000) { text = text.slice(0, 2000); cursorPosition = 2000 } if (kept.ready && text !== s.note.text) s.change({ text: text }) }
                onCursorRectangleChanged: { if (cursorRectangle.y < view.contentY) view.contentY = cursorRectangle.y; else if (cursorRectangle.y + cursorRectangle.height > view.contentY + view.height) view.contentY = cursorRectangle.y + cursorRectangle.height - view.height }
                Keys.onEscapePressed: focus = false
                readonly property bool wants: over.hovered || activeFocus
                onWantsChanged: s.typing(wants)
                Text { visible: !field.text && !field.activeFocus; text: "Write something"; color: "#80443a20"; font: field.font }
            }
        }
        // its colour, and throwing it away
        Row {
            x: 14; y: 11; spacing: 6; opacity: over.hovered || field.activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
            Repeater { model: s.papers.length; Rectangle { required property int index; width: 11; height: 11; radius: 6; color: Qt.darker(s.papers[index], index === s.note.paper ? 1.5 : 1.12); border.width: 1; border.color: "#40000000"; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: s.change({ paper: parent.index }) } } }
        }
        Icon {
            visible: Extras.on("sharenote") && Forum.on; anchors { right: parent.right; top: parent.top; margins: 8; rightMargin: 32 } name: "send"; size: 15; color: "#90443a20"; opacity: over.hovered && field.text ? 1 : 0
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; enabled: parent.opacity > 0; onClicked: Extras.act("sharenote", field.text) }
        }
        Icon {
            anchors { right: parent.right; top: parent.top; margins: 8 } name: "close"; size: 16; color: "#90443a20"; opacity: over.hovered && (s.notes.length > 1 || field.text) ? 1 : 0
            property bool sure: false
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; enabled: parent.opacity > 0
                        onClicked: { if (s.note.text && !parent.sure) { parent.sure = true; parent.name = "delete"; calm.restart(); return } parent.sure = false; parent.name = "close"; const l = s.notes.filter((n, i) => i !== s.at), k = Math.max(0, s.at - 1); s.notes = l.length ? l : [{ text: "", paper: 0 }]; kept.keep(s.notes); s.show(l.length ? k : 0) } }
            Timer { id: calm; interval: 3000; onTriggered: { parent.sure = false; parent.name = "close" } }
        }
    }
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } spacing: 7
        Repeater { model: s.notes.length > 1 ? s.notes.length : 0; Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter; width: index === s.at ? 16 : 8; height: 8; radius: 4; color: s.papers[s.notes[index]?.paper ?? 0]; border.width: 1; border.color: "#50000000"; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: s.show(parent.index) } } }
        Rectangle { visible: s.notes.length < 12; width: 20; height: 20; radius: 10; color: Theme.alpha(Theme.bg, 0.72); Icon { anchors.centerIn: parent; name: "add"; size: 14 } MouseArea { anchors.fill: parent; anchors.margins: -2; cursorShape: Qt.PointingHandCursor; onClicked: { s.notes = [...s.notes, { text: "", paper: (s.note.paper + 1) % s.papers.length }]; kept.keep(s.notes); s.show(s.notes.length - 1) } } }
    }
}
