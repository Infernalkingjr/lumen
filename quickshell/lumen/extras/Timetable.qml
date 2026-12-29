import QtQuick
import QtQuick.Layouts
import ".."
import "IslandRules.js" as Rules

// The classes of a week, typed in once. Every change is kept right away, as soon as a line makes sense.
ExtraWindow {
    id: w
    extra: "timetable"; title: "Timetable"; implicitWidth: 620; implicitHeight: 520
    readonly property var names: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    property int day: Classes.day
    property var rows: []            // this day's lines, as typed: { start, end, name, room }
    function load() { rows = Classes.list.filter(c => c.day === day).map(c => ({ start: Rules.hm(c.start), end: Rules.hm(c.end), name: c.name, room: c.room })) }
    function good(r) { const a = Rules.minute(r.start), b = Rules.minute(r.end); return r.name.trim() !== "" && a >= 0 && b > a }
    function save() { Classes.save([...Classes.list.filter(c => c.day !== day), ...rows.filter(good).map(r => ({ day: day, start: Rules.minute(r.start), end: Rules.minute(r.end), name: r.name, room: r.room }))]) }
    function add() {        // after the last one, and as long
        const l = rows.filter(good).pop(), s = l ? Math.min(1380, Rules.minute(l.end) + 5) : 480, long = l ? Rules.minute(l.end) - Rules.minute(l.start) : 45;
        rows = [...rows, { start: Rules.hm(s), end: Rules.hm(Math.min(1439, s + long)), name: "", room: "" }];
    }
    onDayChanged: load()
    Component.onCompleted: load()

    component Field: Rectangle {
        id: f
        property alias text: input.text
        property string hint
        property bool wrong: false
        signal typed(string text)
        implicitHeight: 36; radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.07); border.width: wrong ? 1 : 0; border.color: Theme.red
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 40; activeFocusOnTab: true
            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            onTextEdited: f.typed(text)
            Label { visible: !input.text; anchors.fill: parent; text: f.hint; color: Theme.muted }
        }
    }

    ColumnLayout {
        anchors.fill: parent; spacing: 12
        Label { text: "Timetable"; font.pixelSize: Theme.px(18); font.weight: Font.Bold }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater { model: w.names; PillButton { required property string modelData; required property int index; implicitHeight: 30; text: modelData.slice(0, 3); primary: w.day === index + 1; onClicked: w.day = index + 1 } }
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: lines.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: lines
                width: parent.width; spacing: 8
                Repeater {
                    model: w.rows.length
                    RowLayout {
                        id: line
                        required property int index
                        readonly property var r: w.rows[index] ?? { start: "", end: "", name: "", room: "" }
                        // changed in place, so the field that's typed in stays
                        function put(key, v) { w.rows[index][key] = v; bad = !w.good(w.rows[index]) && w.rows[index].name.trim() !== ""; w.save() }
                        property bool bad: false
                        spacing: 8
                        Field { text: line.r.start; hint: "8:30"; wrong: line.bad; Layout.preferredWidth: 74; onTyped: t => line.put("start", t) }
                        Field { text: line.r.end; hint: "9:15"; wrong: line.bad; Layout.preferredWidth: 74; onTyped: t => line.put("end", t) }
                        Field { text: line.r.name; hint: "Class"; Layout.fillWidth: true; onTyped: t => line.put("name", t) }
                        Field { text: line.r.room; hint: "Room"; Layout.preferredWidth: 100; onTyped: t => line.put("room", t) }
                        IconButton { icon: "close"; onClicked: { w.rows = w.rows.filter((r, i) => i !== line.index); w.save() } }
                    }
                }
                Label { visible: w.rows.length === 0; text: "Nothing on " + w.names[w.day - 1]; color: Theme.subtext; Layout.topMargin: 6; Layout.leftMargin: 4 }
            }
        }
        RowLayout {
            spacing: 8
            PillButton { icon: "add"; text: "Add a class"; primary: true; onClicked: w.add() }
            PillButton {
                readonly property int from: w.day > 1 ? w.day - 1 : 7
                visible: w.rows.length === 0 && Classes.list.some(c => c.day === from)
                icon: "content_copy"; text: "Same as " + w.names[from - 1]
                onClicked: { w.rows = Classes.list.filter(c => c.day === from).map(c => ({ start: Rules.hm(c.start), end: Rules.hm(c.end), name: c.name, room: c.room })); w.save() }
            }
        }
    }
}
