import QtQuick
import QtQuick.Layouts
import Quickshell
import "when.js" as When
import ".."

// Countdown rings: a ring fills from the day it was added until the day itself
ColumnLayout {
    id: c
    signal typing(bool on)
    property var list: []            // [{ name, day, from }]
    property string said: ""
    readonly property date now: clock.date
    readonly property var today: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    function days(s) { const p = s.split("-"); return Math.round((new Date(p[0], p[1] - 1, p[2]) - today) / 86400000) }
    function put(l) { list = l.slice().sort((a, b) => a.day < b.day ? -1 : 1).slice(0, 6); kept.keep(list) }
    function add(t) {
        const w = When.read(t, today); if (!w) { said = "Put the day at the end, like: Trip 12 June"; return }
        said = ""; put([...list, { name: w.name, day: w.day, from: Qt.formatDate(today, "yyyy-MM-dd") }]);
    }
    Kept { id: kept; name: "countdowns"; onRead: t => { const j = JSON.parse(t); if (Array.isArray(j)) c.list = j.filter(x => typeof x?.name === "string" && /^\d{4}-\d\d-\d\d$/.test(x.day) && /^\d{4}-\d\d-\d\d$/.test(x.from)).slice(0, 6) } }
    spacing: 12
    WidgetTitle { icon: "timelapse"; text: "Countdown"; Layout.fillWidth: true }
    GridLayout {
        visible: c.list.length > 0
        Layout.fillWidth: true; columns: 3; rowSpacing: 14; columnSpacing: 0
        Repeater {
            model: c.list
            ColumnLayout {
                id: one
                required property var modelData
                required property int index
                readonly property int togo: c.days(modelData.day)
                readonly property int whole: Math.max(1, togo - c.days(modelData.from))
                readonly property color ink: togo < 0 ? Theme.muted : togo === 0 ? Theme.green : [Theme.accent, Theme.accent2, Theme.cyan, Theme.yellow, Theme.magenta, Theme.blue][index]
                Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 96; spacing: 6
                HoverHandler { id: over }
                Ring {
                    Layout.alignment: Qt.AlignHCenter; size: 70; line: 6; color: one.ink; value: one.togo <= 0 ? 1 : Math.max(0.02, 1 - one.togo / one.whole)
                    Column {
                        anchors.centerIn: parent; spacing: -2; visible: !over.hovered
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: one.togo === 0 ? "Today" : Math.abs(one.togo); font.family: Theme.big; font.pixelSize: one.togo === 0 ? 15 : Theme.bigPx(22); font.weight: Font.Bold }
                        Label { visible: one.togo !== 0; anchors.horizontalCenter: parent.horizontalCenter; text: (Math.abs(one.togo) === 1 ? "day" : "days") + (one.togo < 0 ? " ago" : ""); font.pixelSize: 10; color: Theme.subtext }
                    }
                    Icon { visible: over.hovered; anchors.centerIn: parent; name: "close"; size: 20; color: Theme.subtext; MouseArea { anchors.fill: parent; anchors.margins: -14; cursorShape: Qt.PointingHandCursor; onClicked: c.put(c.list.filter((x, i) => i !== one.index)) } }
                }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: one.modelData.name; font.pixelSize: 12; font.weight: Font.Medium }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; Layout.topMargin: -5; text: { const p = one.modelData.day.split("-"); return Qt.formatDate(new Date(p[0], p[1] - 1, p[2]), "d MMM") } font.pixelSize: 10; color: Theme.subtext }
            }
        }
    }
    Label { visible: c.said !== ""; text: c.said; font.pixelSize: 11; color: Theme.yellow; Layout.fillWidth: true }
    AddBox { visible: c.list.length < 6; Layout.fillWidth: true; hint: "Trip 12 June"; most: 60; onAdd: t => c.add(t); onTyping: on => c.typing(on) }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
