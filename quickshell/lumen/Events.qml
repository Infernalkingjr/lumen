pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Today's and tomorrow's events, read with `pigeon cal list`. Checked every
// 15 minutes, only while the wallpaper can be seen.
Singleton {
    id: w
    property var events: []
    property bool failed: false
    property bool ready: false
    property real checked: 0
    readonly property date now: clock.date
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    readonly property var shown: events.filter(e => e.allDay || (e.end || e.start) > Qt.formatDateTime(clock.date, "yyyy-MM-ddTHH:mm"))
        .slice(0, 5).map(e => ({ title: e.title || "No title", isToday: e.start.slice(0, 10) <= today, time: e.allDay ? "all day" : e.start.slice(11, 16) }))
    // what to say when there's nothing to list
    readonly property string empty: !ready ? "Loading" : failed ? "Couldn't reach the calendar" : "Nothing today or tomorrow"
    function when(e) { return (e.isToday ? "Today" : "Tomorrow") + (e.time === "all day" ? ", all day" : " " + e.time) }
    readonly property bool onBar: (Prefs.pieces.includes("x.nextevent") || Extras.on("marks")) && !Lumen.islandHidden      // extras
    onOnBarChanged: check()
    function tone(i) { return [Theme.blue, Theme.magenta, Theme.green, Theme.yellow, Theme.cyan][i % 5] }

    Process {
        id: proc
        command: ["timeout", "40", "pigeon", "cal", "list", "--json", "--days", "2"]
        stdout: StdioCollector { id: out }
        onExited: code => {
            w.ready = true;
            try {
                if (code !== 0) throw new Error("exit " + code);
                w.events = JSON.parse(out.text).filter(e => typeof e.start === "string");
                w.failed = false;
            } catch (e) { w.failed = true }
        }
    }
    function check() {
        if ((onBar || Extras.windows.includes("morning") || Extras.windows.includes("evening") || (!Desktop.covered && Desktop.on && Desktop.isOn("calendar"))) && Date.now() - checked > 14.5 * 60000) { checked = Date.now(); proc.running = true }
    }
    function ask() { checked = Date.now(); proc.running = true }       // for an extra that wants to know once
    Connections { target: Desktop; function onCoveredChanged() { w.check() } function onPlacesChanged() { w.check() } }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: w.check() }
    Component.onCompleted: check()
}
