import QtQuick
import QtQuick.Layouts
import ".."
import "StudyRules.js" as Rules

// Homework and tests by subject. "Maths: page 20 friday" says all of it in one line
ColumnLayout {
    id: p
    property bool test: false
    property string subject: ""
    readonly property var read: { const d = Rules.due(line.text, School.today), s = Rules.subject(d.text, School.subjects); return { subject: s.subject || subject, text: s.text, day: d.day } }
    readonly property var groups: Rules.bySubject(School.open)
    readonly property var done: School.work.filter(w => w.done).sort((a, b) => a.done < b.done ? 1 : -1)
    readonly property int late: School.open.filter(w => w.day && w.day < School.today && !w.test).length
    function dayName(d) { const n = Rules.until(d, School.today); return n < -1 || n > 6 ? Qt.formatDate(Rules.date(d), "ddd d MMM") : n < 2 ? Rules.away(n).replace(/^./, c => c.toUpperCase()) : Qt.formatDate(Rules.date(d), "dddd") }
    function add() { const r = read; if (!r.text) return; School.addWork(r.subject, r.text, r.day, test); line.text = "" }
    spacing: 12
    ToolHead {
        title: "Homework and tests"; about: !School.open.length ? "Nothing open" : School.open.length + " open" + (p.late ? ", " + p.late + " late" : ""); warn: p.late > 0
        PillButton { implicitHeight: 30; text: "Homework"; primary: !p.test; onClicked: p.test = false }
        PillButton { implicitHeight: 30; text: "Test"; primary: p.test; onClicked: p.test = true }
    }
    RowLayout {
        spacing: 8
        Entry { id: line; Layout.fillWidth: true; implicitHeight: 42; most: 300; size: 14; focus: true; hint: p.test ? "Biology: cells and tissue, 14 January" : "Maths: page 20 friday"; onEnter: p.add(); Component.onCompleted: input.forceActiveFocus() }
        PillButton { implicitHeight: 42; icon: "add"; text: "Add"; primary: true; enabled: line.text.trim() !== ""; onClicked: p.add() }
    }
    Flow {
        visible: School.subjects.length > 0; Layout.fillWidth: true; spacing: 6
        Repeater { model: School.subjects; PillButton { required property string modelData; implicitHeight: 28; text: modelData; primary: p.read.subject === modelData; onClicked: p.subject = p.subject === modelData ? "" : modelData } }
    }
    Label { visible: line.text.trim() !== ""; text: [p.test ? "Test" : "Homework", p.read.subject || "no subject", p.read.day ? Qt.formatDate(Rules.date(p.read.day), "dddd d MMMM") : "no day"].join(",  "); color: Theme.accent; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
    Flickable {
        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: parent.width; spacing: 4
            component Row_: Rectangle {
                id: row
                required property var modelData
                Layout.fillWidth: true; implicitHeight: Math.max(40, words.implicitHeight + 18); radius: Theme.r(13); color: Theme.alpha(Theme.text, over.hovered ? 0.08 : 0.045)
                HoverHandler { id: over }
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 } spacing: 10
                    Icon { name: row.modelData.done ? "check_circle" : "radio_button_unchecked"; filled: !!row.modelData.done; size: 20; color: row.modelData.done ? Theme.accent : Theme.muted; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: School.flip(row.modelData.id) } }
                    Icon { visible: row.modelData.test; name: "quiz"; size: 17; color: Theme.accent }
                    Label { id: words; text: row.modelData.text; wrapMode: Text.Wrap; Layout.fillWidth: true; font.strikeout: !!row.modelData.done; color: row.modelData.done ? Theme.muted : Theme.text }
                    Label { visible: text !== "" && !row.modelData.done; text: row.modelData.day ? p.dayName(row.modelData.day) : ""; font.pixelSize: Theme.px(12); color: row.modelData.day < School.today && !row.modelData.test ? Theme.red : row.modelData.day <= Rules.plus(School.today, 1) ? Theme.yellow : Theme.subtext }
                    IconButton { implicitWidth: 26; implicitHeight: 26; iconSize: 15; icon: "close"; opacity: over.hovered ? 1 : 0; onClicked: School.dropWork(row.modelData.id) }
                }
            }
            Repeater {
                model: p.groups
                ColumnLayout {
                    id: g
                    required property var modelData
                    Layout.fillWidth: true; Layout.bottomMargin: 8; spacing: 4
                    Label { text: g.modelData.subject || "Other"; color: Theme.subtext; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.leftMargin: 4 }
                    Repeater { model: g.modelData.list; Row_ {} }
                }
            }
            Label { visible: p.done.length > 0; text: "Done"; color: Theme.muted; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.leftMargin: 4 }
            Repeater { model: p.done.slice(0, 12); Row_ {} }
        }
        Label { anchors.centerIn: parent; visible: School.work.length === 0; horizontalAlignment: Text.AlignHCenter; color: Theme.muted; text: "Type it in one line. The day at the end is understood:\ntomorrow, friday, 14 January, in 3 days" }
    }
}
