import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// A plan for the rest of the day, from your to-do list and what's in the calendar. You see what's sent, and it only goes when you press the button
ExtraWindow {
    id: win
    extra: "evplan"; title: "Plan my evening"; implicitWidth: 620; implicitHeight: 620
    readonly property var todo: Todo.rows.filter(r => !r.done).slice(0, 30)
    readonly property var plans: Events.shown.filter(e => e.isToday && !e.allDay)
    property var off: ({})           // left out by hand
    readonly property string what: ["It's " + Theme.time(clock.date) + " now. The evening ends at " + Extras.opt("evplan", "end") + ".", "To do:", ...todo.filter(r => !off[r.text]).map(r => "- " + r.text), "Planned today:", ...(plans.length ? plans.map(e => "- " + e.time + " " + e.title) : ["- nothing"])].join("\n")
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Component.onCompleted: { if (Desktop.pigeon) Events.ask(); if (!Ask.aiName && Ask.ai.use !== "off") Ask.look() }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead { title: "Plan my evening"; about: win.todo.length ? "Click what shouldn't be in it. Nothing else is sent" : "Your to-do list is empty, so there's nothing to plan" }
        Flickable {
            Layout.fillWidth: true; Layout.preferredHeight: Math.min(190, items.height); clip: true; contentHeight: items.height; boundsBehavior: Flickable.StopAtBounds
            Flow {
                id: items
                width: parent.width; spacing: 6
                Repeater {
                    model: win.todo
                    Rectangle {
                        id: it
                        required property var modelData
                        readonly property bool out: win.off[modelData.text] === true
                        width: Math.min(items.width, l.implicitWidth + 24); height: 30; radius: Theme.r(15); color: Theme.alpha(out ? Theme.text : Theme.accent, out ? 0.05 : 0.18)
                        Label { id: l; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } text: it.modelData.text; color: it.out ? Theme.muted : Theme.text; font.strikeout: it.out }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.off = Object.assign({}, win.off, { [it.modelData.text]: !it.out }) }
                    }
                }
            }
        }
        Label { visible: win.plans.length > 0; text: "Planned: " + win.plans.map(e => e.time + " " + e.title).join(", "); color: Theme.subtext; wrapMode: Text.Wrap; maximumLineCount: 3; Layout.fillWidth: true }
        ReadIt { id: read; Layout.fillWidth: true; Layout.fillHeight: answer !== null || busy; bare: true; text: win.what; enabled: win.todo.some(r => !win.off[r.text]); kinds: [{ id: "evening", name: "Plan it", icon: "event_note" }] }
        Item { visible: read.answer === null && !read.busy; Layout.fillHeight: true }
    }
}
