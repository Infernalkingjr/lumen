import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "StudyRules.js" as Rules
import "../TimeRules.js" as Hours

// The first time somebody is here in the morning: the weather, what's planned and one song
Scope {
    id: root
    property string told: ""
    Own { id: kept; name: "morning"; onRead: t => { const j = JSON.parse(t); if (typeof j === "string") root.told = j } }
    IdleMonitor { id: away; timeout: 60; onIsIdleChanged: root.look() }
    Connections { target: Sys; function onLockedChanged() { wait.restart() } }
    Timer { id: wait; interval: 3000; running: true; onTriggered: root.look() }
    SystemClock { precision: SystemClock.Minutes; onDateChanged: root.look() }
    function look() {
        const now = new Date(), day = Rules.key(now), h = now.getHours(); if (h < Extras.opt("morning", "from") || h >= 11 || told === day || !kept.ready || away.isIdle || Sys.locked || Game.on || Lumen.panel || Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen) return;
        told = day; kept.keep(day); Extras.open("morning");
    }
    LazyLoader {
        active: Extras.windows.includes("morning")
        ExtraWindow {
            id: win
            extra: "morning"; title: "Good morning"; implicitWidth: 520; implicitHeight: 660
            Component.onCompleted: { Weather.check(); Events.check() }
            readonly property var classes: Classes.list.filter(c => c.day === Classes.day)
            readonly property var past: Extras.on("songhistory") ? Hours.topSongs(Songs.list, Rules.key(new Date()).slice(0, 7)) : []
            readonly property var hum: DesktopEntries.byId("local.hum.Player")
            ColumnLayout {
                anchors.fill: parent; spacing: 10
                ColumnLayout { spacing: 0; Layout.bottomMargin: 4; Label { text: "Good morning"; font.family: Theme.big; font.pixelSize: Theme.px(34); font.weight: Font.Bold } Label { text: Qt.formatDate(new Date(), "dddd, d MMMM"); color: Theme.subtext; font.pixelSize: Theme.px(15) } }
                Rectangle {
                    visible: Desktop.pigeon || Weather.ready; Layout.fillWidth: true; implicitHeight: 74; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 } spacing: 14
                        Icon { name: Weather.ready ? Weather.icon(Weather.now.sky, false) : "partly_cloudy_day"; size: 38; filled: true; color: Weather.ready ? Weather.tone(Weather.now.sky) : Theme.muted }
                        ColumnLayout { visible: Weather.ready; spacing: 0; Layout.fillWidth: true; Label { text: Weather.temp + "  " + Weather.sky; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true } Label { text: Weather.place + ".  " + Weather.range(0) + (Weather.days[0]?.rain_chance > 0 ? "  Rain " + Weather.days[0].rain_chance + "%" : ""); color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true } }
                        Label { visible: !Weather.ready && Desktop.town !== ""; text: Weather.problem || "Getting the weather"; color: Theme.subtext; Layout.fillWidth: true }
                        Entry { visible: Desktop.town === ""; Layout.fillWidth: true; hint: "Your town, for the weather"; onEnter: t => { if (t.trim()) { Desktop.setTown(t); Weather.check(true) } } }
                    }
                }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: col
                        width: parent.width; spacing: 10
                        DayPart { icon: "school"; name: "Classes"; tint: Theme.green; lines: win.classes.slice(0, 7).map(c => ({ text: c.name, more: Theme.time(new Date(2000, 0, 1, 0, c.start)) + (c.room ? ", " + c.room : "") })) }
                        DayPart { icon: "event"; name: "Planned"; lines: Desktop.pigeon ? Events.shown.filter(e => e.isToday).map(e => ({ text: e.title, more: e.time })) : []; empty: win.classes.length || School.soon.length || tasks.lines.length ? "" : "Nothing planned today" }
                        DayPart { icon: "assignment"; name: "Due"; tint: Theme.yellow; lines: School.soon.map(w => ({ text: (w.subject ? w.subject + ": " : "") + w.text, more: Rules.cap((w.test ? "test " : "") + Rules.away(Rules.until(w.day, School.today))), bad: w.day < School.today })) }
                        DayPart { id: tasks; icon: "checklist"; name: "To-do"; tint: Theme.magenta; lines: Todo.rows.filter(r => !r.done && r.when && (r.late || r.rank < 2)).slice(0, 5).map(r => ({ text: r.text, more: r.when, bad: r.late })) }
                    }
                }
                Rectangle {
                    visible: Play.has || win.hum !== null; Layout.fillWidth: true; implicitHeight: 64; radius: Theme.r(18); color: Theme.alpha(Theme.accent, 0.13)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 14 } spacing: 12
                        Rectangle { implicitWidth: 42; implicitHeight: 42; radius: Theme.r(11); color: Theme.alpha(Theme.accent, 0.2); clip: true; Icon { anchors.centerIn: parent; name: "music_note"; color: Theme.accent } Image { anchors.fill: parent; source: Play.has ? Play.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(84, 84) } }
                        ColumnLayout { spacing: 0; Layout.fillWidth: true; Label { text: Play.has ? Play.title : win.past[0]?.t ?? "One song to start with"; font.weight: Font.DemiBold; Layout.fillWidth: true } Label { text: Play.has ? Play.artist : win.past[0] ? win.past[0].a + ", your most played this month" : ""; visible: text !== ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true } }
                        PillButton { icon: Play.playing ? "pause" : "play_arrow"; text: Play.has ? (Play.playing ? "Pause" : "Play") : "Open hum"; primary: true; onClicked: Play.has ? Play.toggle() : win.hum.execute() }
                    }
                }
            }
        }
    }
}
