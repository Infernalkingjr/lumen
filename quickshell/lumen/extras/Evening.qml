import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules
import "../TimeRules.js" as Hours
import "IslandRules.js" as Clock

// What today was, in the evening. Only what Lumen counted anyway: parts that are off aren't there
Scope {
    id: root
    property string told: ""
    readonly property bool focus: FocusLog.today !== ""      // counts while this is on
    Own { id: kept; name: "evening"; onRead: t => { const j = JSON.parse(t); if (typeof j === "string") root.told = j } }
    SystemClock {
        precision: SystemClock.Minutes
        onDateChanged: {
            const at = Clock.minute(Extras.opt("evening", "at")), day = Rules.key(date); if (at < 0 || date.getHours() * 60 + date.getMinutes() < at || root.told === day || !kept.ready || Sys.locked) return;
            root.told = day; kept.keep(day); School.tell({ key: "evening", app: "Today", icon: "bedtime", title: "That was today", text: "What you did, and what's tomorrow", button: "Look", run: () => Extras.open("evening") });
        }
    }
    LazyLoader {
        active: Extras.windows.includes("evening")
        ExtraWindow {
            id: win
            extra: "evening"; title: "Today"; implicitWidth: 520; implicitHeight: 600
            Component.onCompleted: Events.check()
            readonly property string today: Rules.key(new Date())
            readonly property string next: Rules.plus(today, 1)
            readonly property var f: FocusLog.days[today] ?? { min: 0, done: 0 }
            readonly property var screen: Extras.on("screentime") ? Hours.top(Times.all.days[today]).filter(a => a.seconds >= 60) : []
            readonly property var songs: Extras.on("songhistory") ? Songs.list.filter(s => Rules.key(new Date(s.at)) === today) : []
            readonly property var work: School.work.filter(w => w.done === today)
            readonly property var classes: Classes.list.filter(c => c.day === (Rules.date(next).getDay() || 7))
            readonly property var due: School.open.filter(w => w.day === next)
            ColumnLayout {
                anchors.fill: parent; spacing: 10
                ColumnLayout { spacing: 0; Layout.bottomMargin: 4; Label { text: "Today"; font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold } Label { text: Qt.formatDate(new Date(), "dddd, d MMMM"); color: Theme.subtext; font.pixelSize: Theme.px(15) } }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: col
                        width: parent.width; spacing: 10
                        DayPart { icon: "timer"; name: "Focus"; lines: win.f.min >= 1 ? [{ text: Rules.long(win.f.min), more: win.f.done ? win.f.done + (win.f.done === 1 ? " timer finished" : " timers finished") : "" }] : []; empty: "No focus timer today" }
                        DayPart { icon: "assignment_turned_in"; name: "Homework you finished"; tint: Theme.green; lines: win.work.map(w => ({ text: w.text, more: w.subject })) }
                        DayPart { icon: "hourglass_bottom"; name: "In front of the screen"; tint: Theme.yellow; lines: win.screen.length ? [{ text: Hours.long(win.screen.reduce((n, a) => n + a.seconds, 0)), more: win.screen.slice(0, 3).map(a => Times.name(a.id)).join(", ") }] : [] }
                        DayPart { icon: "music_note"; name: "Music"; tint: Theme.magenta; lines: win.songs.length ? [{ text: win.songs.length + (win.songs.length === 1 ? " song" : " songs"), more: "Last: " + win.songs[win.songs.length - 1].t }] : [] }
                        DayPart { icon: "wb_twilight"; name: "Tomorrow"; tint: Theme.cyan; empty: "Nothing yet"; lines: [...(win.classes[0] ? [{ text: win.classes[0].name + " first", more: Theme.time(new Date(2000, 0, 1, 0, win.classes[0].start)) + (win.classes[0].room ? ", " + win.classes[0].room : "") }] : []), ...win.due.map(w => ({ text: (w.subject ? w.subject + ": " : "") + w.text, more: w.test ? "Test" : "Due" })), ...(Desktop.pigeon ? Events.shown.filter(e => !e.isToday).map(e => ({ text: e.title, more: e.time })) : [])] }
                    }
                }
                RowLayout {
                    spacing: 8
                    PillButton { visible: Extras.on("dayline"); icon: "edit"; text: "A line about it"; onClicked: { Extras.shut("evening"); Extras.open("dayline") } }
                    PillButton { visible: Extras.on("packbag"); icon: "backpack"; text: "Your bag"; onClicked: { Extras.shut("evening"); Extras.open("packbag") } }
                    PillButton { visible: Extras.on("goodnight"); icon: "bedtime"; text: "Good night"; onClicked: { Extras.shut("evening"); Extras.open("goodnight") } }
                }
            }
        }
    }
}
