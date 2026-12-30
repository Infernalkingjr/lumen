import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Two weeks of everybody's calendars on one page, a colour for each. Read through Pigeon, from the calendars that are shared with you
ExtraWindow {
    id: win
    extra: "familycal"; title: "Everybody's calendar"; implicitWidth: 1080; implicitHeight: 660
    property var events: []
    property string say: "Asking"
    property int week: 0
    property var off: ({})
    readonly property date first: { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7 + week * 7) }
    readonly property var who: [...new Set(events.map(e => e.calendar || "Calendar"))].slice(0, 12)
    readonly property var inks: [Theme.accent, Theme.green, Theme.yellow, Theme.magenta, Theme.cyan, Theme.red]
    function ink(c) { return inks[Math.max(0, who.indexOf(c || "Calendar")) % inks.length] }
    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    onWeekChanged: soon.restart()
    Timer { id: soon; interval: 250; running: true; onTriggered: if (ask.running) restart(); else { win.say = "Asking"; ask.running = true } }
    Process {
        id: ask
        command: ["timeout", "60", "pigeon", "cal", "list", "--json", "--from", win.key(win.first), "--days", "14"]
        stdout: StdioCollector { id: out }
        onExited: code => { try { if (code !== 0) throw 0; win.events = JSON.parse(out.text).filter(e => typeof e?.start === "string"); win.say = "" } catch (e) { win.say = Desktop.pigeon ? "Couldn't reach the calendar" : "This needs Pigeon, with a Google account" } }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: Qt.formatDate(win.first, "d MMMM") + " to " + Qt.formatDate(new Date(win.first.getTime() + 13.5 * 86400000), "d MMMM"); about: win.say || (win.events.length ? "Click a name to hide it" : "Nothing planned"); warn: win.say !== "" && win.say !== "Asking"
            IconButton { icon: "chevron_left"; onClicked: win.week -= 2 }
            PillButton { text: "Now"; enabled: win.week !== 0; onClicked: win.week = 0 }
            IconButton { icon: "chevron_right"; onClicked: win.week += 2 }
        }
        Flow {
            Layout.fillWidth: true; spacing: 6; visible: win.who.length > 0
            Repeater {
                model: win.who
                Rectangle {
                    id: chip
                    required property string modelData
                    width: cr.width + 22; height: 28; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07); opacity: win.off[modelData] ? 0.4 : 1
                    Row { id: cr; anchors.centerIn: parent; spacing: 7; Rectangle { width: 9; height: 9; radius: 4.5; color: win.ink(chip.modelData); anchors.verticalCenter: parent.verticalCenter } Label { text: chip.modelData; font.pixelSize: Theme.px(12) } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.off = Object.assign({}, win.off, { [chip.modelData]: !win.off[chip.modelData] }) }
                }
            }
        }
        GridLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; rowSpacing: 6; columnSpacing: 6
            Repeater {
                model: 14
                Rectangle {
                    id: cell
                    required property int index
                    readonly property date day: new Date(win.first.getFullYear(), win.first.getMonth(), win.first.getDate() + index)
                    readonly property string k: win.key(day)
                    readonly property bool today: k === win.key(new Date())
                    // an event of a few days is on each of them. One without a time ends on the day after
                    readonly property var list: win.events.filter(e => !win.off[e.calendar || "Calendar"] && e.start.slice(0, 10) <= k && (e.allDay ? (e.end || "").slice(0, 10) > k || e.start.slice(0, 10) === k : (e.end || e.start).slice(0, 10) >= k)).sort((a, b) => (b.allDay ? 1 : 0) - (a.allDay ? 1 : 0) || (a.start < b.start ? -1 : 1))
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1; radius: Theme.r(14); clip: true
                    color: Theme.alpha(today ? Theme.accent : Theme.text, today ? 0.12 : 0.045)
                    Column {
                        anchors { fill: parent; margins: 9 } spacing: 3
                        Label { text: Qt.formatDate(cell.day, "ddd d"); color: cell.today ? Theme.accent : Theme.subtext; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold }
                        Repeater {
                            model: cell.list.slice(0, 7)
                            Row {
                                id: ev
                                required property var modelData
                                width: parent.width; spacing: 5
                                Rectangle { width: 3; height: 13; radius: 1.5; color: win.ink(ev.modelData.calendar); anchors.verticalCenter: parent.verticalCenter }
                                Label { width: parent.width - 8; font.pixelSize: Theme.px(11); text: (ev.modelData.allDay ? "" : Theme.time(new Date(ev.modelData.start), true) + " ") + (ev.modelData.title ?? "") }
                            }
                        }
                        Label { visible: cell.list.length > 7; text: cell.list.length - 7 + " more"; color: Theme.muted; font.pixelSize: Theme.px(10) }
                    }
                }
            }
        }
    }
}
