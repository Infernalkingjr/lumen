import QtQuick
import QtQuick.Layouts
import ".."
import "../TimeRules.js" as Rules

// What was played and when, and the most played songs of a month
ExtraWindow {
    id: win
    extra: "topsongs"; title: "Song history"; implicitWidth: 520; implicitHeight: 620
    property bool top: false
    property int back: 0             // months ago
    readonly property date month: { const n = new Date(); return new Date(n.getFullYear(), n.getMonth() - back, 1, 12) }
    readonly property string key: Rules.day(month).slice(0, 7)
    readonly property var best: Rules.topSongs(Songs.list, key)
    readonly property var people: Rules.topArtists(Songs.list, key)
    readonly property var late: Songs.list.slice().reverse()
    readonly property string today: Rules.day(new Date())
    function when(at) { const d = new Date(at), k = Rules.day(d); return k === today ? "Today" : k === Rules.day(Rules.back(new Date(), 1)) ? "Yesterday" : Qt.formatDate(d, "dddd d MMMM") }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            PillButton { text: "What was on"; primary: !win.top; onClicked: win.top = false }
            PillButton { text: "Top songs"; primary: win.top; onClicked: win.top = true }
            Item { Layout.fillWidth: true }
            PillButton { visible: !Extras.on("songhistory"); text: "Start keeping"; primary: true; onClicked: Extras.setOn("songhistory", true) }
            IconButton { visible: win.top; icon: "chevron_left"; onClicked: win.back++ }
            Label { visible: win.top; text: Qt.formatDate(win.month, "MMMM"); font.weight: Font.DemiBold }
            IconButton { visible: win.top; enabled: win.back > 0; opacity: enabled ? 1 : 0.3; icon: "chevron_right"; onClicked: win.back-- }
        }
        // the month in one look
        Rectangle {
            visible: win.top && win.best.length > 0
            Layout.fillWidth: true; implicitHeight: 92; radius: Theme.r(18); color: Theme.accent
            RowLayout {
                anchors { fill: parent; margins: 18 } spacing: 16
                ColumnLayout { spacing: 2; Layout.fillWidth: true; Label { text: win.best[0]?.t ?? ""; color: Theme.accentFg; font.family: Theme.big; font.pixelSize: Theme.px(22); font.weight: Font.Bold; Layout.fillWidth: true } Label { text: (win.best[0]?.a ? win.best[0].a + ", " : "") + (win.best[0]?.times ?? 0) + (win.best[0]?.times === 1 ? " time" : " times"); color: Theme.alpha(Theme.accentFg, 0.8); Layout.fillWidth: true } }
                ColumnLayout { spacing: 2; Label { text: win.people[0] ? "Mostly " + win.people[0].a : ""; color: Theme.accentFg; font.weight: Font.DemiBold; Layout.maximumWidth: 180; Layout.alignment: Qt.AlignRight } Label { text: win.best.reduce((n, s) => n + s.times, 0) + " songs played"; color: Theme.alpha(Theme.accentFg, 0.8); Layout.alignment: Qt.AlignRight } }
            }
        }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            model: win.top ? win.best.slice(0, 50) : win.late.slice(0, 1000)
            Label { anchors.centerIn: parent; visible: list.count === 0; text: win.top ? "Nothing that month" : Extras.on("songhistory") ? "Songs show up here once you've heard half a minute of them" : "Nothing kept yet"; color: Theme.subtext }
            delegate: ColumnLayout {
                id: row
                required property var modelData
                required property int index
                readonly property bool first: !win.top && (index === 0 || Rules.day(new Date(win.late[index - 1]?.at ?? 0)) !== Rules.day(new Date(modelData.at ?? 0)))
                width: list.width; spacing: 0
                Label { visible: row.first; text: row.first ? win.when(row.modelData.at) : ""; color: Theme.subtext; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.topMargin: row.index ? 12 : 0; Layout.bottomMargin: 4; Layout.leftMargin: 4 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 42; radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.04)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 } spacing: 14
                        Label { text: win.top ? row.index + 1 : Theme.time(new Date(row.modelData.at)); color: Theme.accent; font.weight: Font.DemiBold; font.features: { "tnum": 1 } Layout.preferredWidth: win.top ? 22 : 56 }
                        Label { text: row.modelData.t; font.weight: Font.DemiBold; Layout.maximumWidth: 260 }
                        Label { text: row.modelData.a; color: Theme.subtext; Layout.fillWidth: true }
                        Label { visible: win.top; text: win.top ? row.modelData.times + "×" : ""; color: Theme.subtext }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Label { text: "Only on this computer"; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            PillButton { property bool sure: false; implicitHeight: 28; text: sure ? "Really forget?" : "Forget it all"; danger: sure; onClicked: { if (sure) Songs.forget(); sure = !sure } }
        }
    }
}
