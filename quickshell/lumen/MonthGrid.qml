import QtQuick
import Quickshell

// The days of a month. `offset` is how many months from now.
Column {
    id: g
    property int offset: 0
    property real cellW: 34
    property real cellH: 28
    property real size: 12
    property int letters: 2          // of each day's name
    property int weight: Font.Medium
    property color ink: Theme.text
    property color dim: Theme.subtext
    property color mark: Theme.accent
    property color markInk: Theme.accentFg
    readonly property date first: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)
    readonly property int start: Qt.locale().firstDayOfWeek % 7
    readonly property int lead: (first.getDay() - start + 7) % 7
    readonly property int count: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    readonly property int today: offset === 0 ? clock.date.getDate() : 0
    readonly property string title: Qt.formatDate(first, "MMMM")
    readonly property string year: Qt.formatDate(first, "yyyy")
    width: cellW * 7
    Row {
        Repeater {
            model: 7
            Label {
                required property int index
                readonly property int day: (index + g.start) % 7
                width: g.cellW; height: g.cellH; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone
                text: Qt.locale().dayName(day, Locale.ShortFormat).slice(0, g.letters)
                font.pixelSize: g.size; font.weight: Font.DemiBold; color: g.dim
            }
        }
    }
    Grid {
        columns: 7
        Repeater {
            model: g.lead + g.count
            Item {
                id: c
                required property int index
                readonly property int n: index - g.lead + 1
                width: g.cellW; height: g.cellH
                Rectangle { anchors.centerIn: parent; visible: c.n === g.today; width: Math.min(g.cellW, g.cellH) + (g.cellH < 24 ? 2 : 0); height: width; radius: width / 2; color: g.mark }
                Label { anchors.centerIn: parent; visible: c.n > 0; text: c.n; elide: Text.ElideNone; font.pixelSize: g.size; font.features: { "tnum": 1 }
                        font.weight: c.n === g.today ? Font.Bold : g.weight
                        color: c.n === g.today ? g.markInk : (g.start + c.index) % 7 % 6 === 0 ? g.dim : g.ink }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
