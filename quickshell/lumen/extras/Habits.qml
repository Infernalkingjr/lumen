import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Habits: the last seven days as dots, the last one is today. Yesterday can still be put right by clicking it
ColumnLayout {
    id: h
    signal typing(bool on)
    property var list: []            // [{ name, days: ["2026-01-31", …] }]
    readonly property var days: { const d = clock.date, l = []; for (let i = 6; i >= 0; i--) l.push(new Date(d.getFullYear(), d.getMonth(), d.getDate() - i)); return l }
    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function streak(l) { const has = new Set(l), d = new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()); let n = 0; if (!has.has(key(d))) d.setDate(d.getDate() - 1); while (has.has(key(d))) { n++; d.setDate(d.getDate() - 1) } return n }
    function put(l) { list = l; kept.keep(l) }
    function flip(i, day) { put(list.map((x, k) => k !== i ? x : { name: x.name, days: x.days.includes(day) ? x.days.filter(d => d !== day) : [...x.days, day].sort().slice(-400) })) }
    Kept { id: kept; name: "habits"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j)) h.list = j.filter(x => typeof x?.name === "string").slice(0, 8).map(x => ({ name: x.name.slice(0, 40), days: Array.isArray(x.days) ? x.days.filter(d => /^\d{4}-\d\d-\d\d$/.test(d)) : [] })) } }
    spacing: 8
    RowLayout {
        Layout.fillWidth: true; spacing: 0
        WidgetTitle { icon: "check_box"; text: "Habits"; Layout.fillWidth: true }
        Repeater { model: h.list.length ? h.days : []; Label { required property var modelData; required property int index; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter; text: Qt.formatDate(modelData, "ddd")[0]; font.pixelSize: 10; font.weight: index === 6 ? Font.Bold : Font.Normal; color: index === 6 ? Theme.accent : Theme.muted } }
    }
    Repeater {
        model: h.list.length
        RowLayout {
            id: row
            required property int index
            readonly property var it: h.list[index] ?? { name: "", days: [] }
            readonly property int run: h.streak(it.days)
            Layout.fillWidth: true; spacing: 0
            HoverHandler { id: over }
            Label { text: row.it.name; Layout.maximumWidth: 200; font.weight: Font.Medium }
            Label { visible: row.run > 1 && !over.hovered; text: "  " + row.run; font.pixelSize: 11; color: Theme.accent; font.weight: Font.DemiBold }
            Icon { visible: over.hovered; name: "close"; size: 14; color: Theme.muted; Layout.leftMargin: 6; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: h.put(h.list.filter((x, k) => k !== row.index)) } }
            Item { Layout.fillWidth: true }
            Repeater {
                model: h.days
                Item {
                    id: day
                    required property var modelData
                    required property int index
                    readonly property bool done: row.it.days.includes(h.key(modelData))
                    implicitWidth: 20; implicitHeight: 20
                    Rectangle { anchors.centerIn: parent; width: day.done ? 14 : 12; height: width; radius: Theme.r(width / 2); color: day.done ? Theme.accent : "transparent"; border.width: day.done ? 0 : 1.5; border.color: Theme.alpha(Theme.text, day.index === 6 ? 0.55 : 0.2); opacity: day.done && day.index < 6 ? 0.62 : 1; Behavior on width { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutBack } } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: h.flip(row.index, h.key(day.modelData)) }
                }
            }
        }
    }
    AddBox { visible: h.list.length < 8; Layout.fillWidth: true; Layout.topMargin: 2; hint: "A habit to keep"; most: 40; onAdd: t => h.put([...h.list, { name: t, days: [] }]); onTyping: on => h.typing(on) }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
