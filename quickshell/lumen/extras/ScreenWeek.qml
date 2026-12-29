import QtQuick
import QtQuick.Layouts
import ".."
import "../TimeRules.js" as Rules

// Screen time: the week as bars, the apps of one day, and a limit for each
ExtraWindow {
    id: win
    extra: "screenweek"; title: "Screen time"; implicitWidth: 560; implicitHeight: 620
    readonly property var days: Rules.week(new Date())
    property string day: days[6]
    property string open: ""         // the app whose limits are open
    readonly property var apps: Rules.top(Times.all.days[day]).filter(a => a.seconds >= 60 || a.seconds > 0 && day === days[6]).slice(0, 30)
    readonly property real most: Math.max(3600, ...days.map(d => Rules.total(Times.all.days[d])))
    readonly property real average: { const l = days.map(d => Rules.total(Times.all.days[d])).filter(n => n > 0); return l.length ? l.reduce((a, b) => a + b, 0) / l.length : 0 }
    function dayName(d) { return d === days[6] ? "Today" : Qt.formatDate(Rules.date(d), "dddd") }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0; Layout.fillWidth: true
                Label { text: Rules.long(Rules.total(Times.all.days[win.day])); font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold; Layout.fillWidth: true }
                Label { text: win.dayName(win.day) + (win.average ? ",  " + Rules.long(win.average) + " a day this week" : ""); color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
            }
            PillButton { visible: !Extras.on("screentime"); text: "Start counting"; primary: true; onClicked: Extras.setOn("screentime", true) }
        }
        Item {
            Layout.fillWidth: true; implicitHeight: 150
            readonly property int hours: Math.ceil(win.most / 3600)
            id: chart
            Repeater {
                model: [1, 0.5]
                Item {
                    required property real modelData
                    y: 122 - 112 * modelData * chart.hours * 3600 / (chart.hours * 3600); width: chart.width
                    Rectangle { width: parent.width - 40; height: 1; color: Theme.alpha(Theme.text, 0.08) }
                    Label { anchors { right: parent.right; verticalCenter: parent.top } text: Math.round(chart.hours * parent.modelData * 10) / 10 + " h"; color: Theme.muted; font.pixelSize: Theme.px(10) }
                }
            }
            Repeater {
                model: win.days
                Item {
                    id: col
                    required property string modelData
                    required property int index
                    readonly property bool on: win.day === modelData
                    readonly property real s: Rules.total(Times.all.days[modelData])
                    width: (chart.width - 40) / 7; height: chart.height; x: index * width
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; width: 30; topLeftRadius: Theme.r(8); topRightRadius: Theme.r(8); height: col.s ? Math.max(4, 112 * col.s / (chart.hours * 3600)) : 2; y: 122 - height
                        color: col.on ? Theme.accent : Theme.alpha(Theme.accent, over.containsMouse ? 0.55 : 0.35)
                    }
                    Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: Qt.formatDate(Rules.date(col.modelData), "ddd"); color: col.on ? Theme.text : Theme.subtext; font.pixelSize: Theme.px(11); font.weight: col.on ? Font.Bold : Font.Medium }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.day = col.modelData }
                }
            }
        }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
            model: win.apps.length
            Label { anchors.centerIn: parent; visible: win.apps.length === 0; text: win.day === win.days[6] && Extras.on("screentime") ? "Counting. Come back in a minute" : "Nothing counted that day"; color: Theme.subtext }
            delegate: Rectangle {
                id: row
                required property int index
                readonly property var app: win.apps[index] ?? ({ id: "", seconds: 0 })
                readonly property int limit: Times.all.limits[app.id] ?? 0
                readonly property bool over: limit > 0 && app.seconds >= limit * 60
                width: list.width; height: win.open === app.id ? 92 : 50; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.05); clip: true
                RowLayout {
                    x: 12; width: parent.width - 20; height: 50; spacing: 12
                    Image { source: Hidden.icon(row.app.id); sourceSize: Qt.size(56, 56); Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
                    ColumnLayout {
                        spacing: 5; Layout.fillWidth: true
                        RowLayout { Label { text: Times.name(row.app.id); font.weight: Font.DemiBold; Layout.fillWidth: true } Label { text: row.app.seconds < 60 ? "Under a minute" : Rules.long(row.app.seconds); color: row.over ? Theme.yellow : Theme.subtext; font.pixelSize: Theme.px(12) } }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: Theme.alpha(Theme.text, 0.1)
                            // against the limit if there's one, or else the app used most
                            Rectangle { height: 4; radius: 2; width: parent.width * Math.min(1, row.app.seconds / (row.limit ? row.limit * 60 : Math.max(1, win.apps[0]?.seconds ?? 1))); color: row.over ? Theme.yellow : Theme.accent }
                        }
                    }
                    PillButton { implicitHeight: 28; text: Rules.limitName(row.limit); primary: row.limit > 0; onClicked: win.open = win.open === row.app.id ? "" : row.app.id }
                }
                Row {
                    x: 12; y: 52; spacing: 5; visible: win.open === row.app.id
                    Repeater { model: Rules.LIMITS; PillButton { required property int modelData; implicitHeight: 28; implicitWidth: modelData ? 54 : 74; text: Rules.limitName(modelData).replace(" min", "m"); primary: row.limit === modelData; onClicked: { Times.setLimit(row.app.id, modelData); win.open = "" } } }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Label { text: "Only on this computer. A limit gives you one notification, it never closes anything."; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            PillButton { property bool sure: false; implicitHeight: 28; text: sure ? "Really forget?" : "Forget it all"; danger: sure; onClicked: { if (sure) Times.forget(); sure = !sure } }
        }
    }
}
