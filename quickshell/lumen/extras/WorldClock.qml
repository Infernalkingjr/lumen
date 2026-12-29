import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

ColumnLayout {
    id: w
    readonly property string typed: Extras.opt("worldclock", "places")
    readonly property var list: typed.split(",").map(s => s.trim()).filter(s => s).slice(0, 6).map(s => ({ typed: s, at: Places.get(s) }))
    readonly property string zones: list.map(p => p.at?.zone ?? "").join()
    spacing: 10
    onZonesChanged: Places.askShifts(zones.split(","))
    onTypedChanged: typing.restart()
    Component.onCompleted: { typing.start(); Places.askShifts(zones.split(",")) }
    Timer { id: typing; interval: 1800; onTriggered: w.list.forEach(p => Places.look(p.typed)) }
    WidgetTitle { icon: "public"; text: "World clocks"; Layout.fillWidth: true }
    Repeater {
        model: w.list
        RowLayout {
            id: row
            required property var modelData
            readonly property var shift: modelData.at?.zone ? Places.shifts[modelData.at.zone] : undefined
            readonly property bool known: shift !== undefined
            readonly property date there: new Date(clock.date.getTime() + ((shift ?? 0) + clock.date.getTimezoneOffset()) * 60000)
            readonly property bool day: there.getHours() >= 7 && there.getHours() < 19
            readonly property real ahead: ((shift ?? 0) + clock.date.getTimezoneOffset()) / 60
            Layout.fillWidth: true; spacing: 12
            // a small clock, light by day and dark by night
            Rectangle {
                implicitWidth: 34; implicitHeight: 34; radius: 17; color: row.day ? Theme.mix(Theme.text, Theme.yellow, 0.12) : Theme.mix(Theme.bg, Theme.blue, 0.2); border.width: 1; border.color: Theme.alpha(Theme.text, 0.25)
                visible: row.known
                readonly property color hand: row.day ? Theme.bg : Theme.text
                Rectangle { x: 16; y: 8; width: 2.4; height: 10; radius: 1.2; color: parent.hand; antialiasing: true; transformOrigin: Item.Bottom; rotation: (row.there.getHours() % 12 + row.there.getMinutes() / 60) * 30 }
                Rectangle { x: 16.2; y: 5; width: 1.6; height: 13; radius: 0.8; color: parent.hand; antialiasing: true; transformOrigin: Item.Bottom; rotation: row.there.getMinutes() * 6 }
            }
            ColumnLayout {
                spacing: 0; Layout.fillWidth: true
                Label { text: row.modelData.at?.name ?? row.modelData.typed; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { font.pixelSize: 11; color: Theme.subtext; Layout.fillWidth: true
                        text: row.modelData.at === null ? "No such place" : !row.known ? "Looking for it" : [row.there.getDate() === clock.date.getDate() ? "Today" : row.ahead > 0 ? "Tomorrow" : "Yesterday", row.ahead === 0 ? "same time" : (Math.abs(row.ahead) + (Math.abs(row.ahead) === 1 ? " hour " : " hours ") + (row.ahead > 0 ? "ahead" : "behind"))].join(", ") }
            }
            Label { visible: row.known; text: Theme.time(row.there); font.family: Theme.big; font.pixelSize: Theme.bigPx(21); font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: if (date.getMinutes() === 0) Places.askShifts(w.zones.split(",")) }
}
