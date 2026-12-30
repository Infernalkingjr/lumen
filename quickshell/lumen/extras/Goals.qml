import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// Goals for the year with a bar each. "Read 12 books" counts to 12, one without a number is done or not. The line across is how far the year is
ColumnLayout {
    id: g
    signal typing(bool on)
    property var list: []            // [{ name, to, at, year }]
    readonly property int year: clock.date.getFullYear()
    readonly property var mine: list.filter(x => x.year === year)
    readonly property real gone: Rules.yearPart(clock.date)
    function put(l) { list = l; kept.keep(l) }
    function step(x, by) { put(list.map(y => y !== x ? y : Object.assign({}, y, { at: Math.max(0, Math.min(y.to, y.at + by)) }))) }
    Own { id: kept; name: "goals"; onRead: t => g.list = Rules.cleanGoals(JSON.parse(t)) }
    SystemClock { id: clock; precision: SystemClock.Hours }
    spacing: 9
    RowLayout { Layout.fillWidth: true; WidgetTitle { icon: "flag"; text: String(g.year); Layout.fillWidth: true } Label { text: Math.floor(g.gone * 100) + "% of it gone"; color: Theme.subtext; font.pixelSize: 11 } }
    Repeater {
        model: g.mine.length
        ColumnLayout {
            id: row
            required property int index
            readonly property var it: g.mine[index] ?? { name: "", to: 1, at: 0 }
            readonly property bool done: it.at >= it.to
            Layout.fillWidth: true; spacing: 5
            HoverHandler { id: over }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Label { text: row.it.name; Layout.fillWidth: true; font.weight: Font.Medium; color: row.done ? Theme.subtext : Theme.text }
                IconButton { visible: over.hovered; implicitWidth: 22; implicitHeight: 22; iconSize: 14; icon: "close"; onClicked: g.put(g.list.filter(y => y !== row.it)) }
                IconButton { visible: over.hovered && row.it.at > 0; implicitWidth: 22; implicitHeight: 22; iconSize: 14; icon: row.it.to > 1 ? "remove" : "undo"; onClicked: g.step(row.it, -1) }
                IconButton { visible: over.hovered && !row.done; implicitWidth: 22; implicitHeight: 22; iconSize: 14; icon: row.it.to > 1 ? "add" : "check"; onClicked: g.step(row.it, 1) }
                Label { visible: !over.hovered; text: row.done ? "Done" : row.it.to > 1 ? row.it.at + " of " + row.it.to : ""; font.pixelSize: 11; font.weight: Font.DemiBold; color: row.done ? Theme.green : Theme.subtext }
            }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.alpha(Theme.text, 0.1)
                Rectangle { height: 6; radius: 3; width: parent.width * Math.min(1, row.it.at / row.it.to); color: row.done ? Theme.green : Theme.accent; Behavior on width { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } } }
                Rectangle { visible: !row.done && row.it.to > 1; x: parent.width * g.gone - 1; y: -2; width: 2; height: 10; radius: 1; color: Theme.text }
            }
        }
    }
    AddBox { visible: g.mine.length < 8; Layout.fillWidth: true; hint: g.mine.length ? "One more" : "Read 12 books"; most: 60; onAdd: t => { const n = Rules.goal(t); if (n) g.put([...g.list, Object.assign(n, { year: g.year })]) } onTyping: on => g.typing(on) }
}
