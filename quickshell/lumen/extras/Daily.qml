import QtQuick
import Quickshell
import ".."
import "ToolRules.js" as Rules

// Once a day: the weather, what's planned and what has to be done. If nobody is there then, it waits for four hours
Scope {
    id: root
    readonly property int at: Rules.clock(Extras.opt("daily", "time"))
    readonly property int minute: clock.date.getHours() * 60 + clock.date.getMinutes()
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    readonly property bool due: file.ready && at >= 0 && minute >= at && minute < at + 240 && last !== today && !Sys.locked && !wait.running
    property string last: ""
    Kept { id: file; name: "daily"; onRead: j => root.last = String(JSON.parse(j)?.day ?? "") }
    onDueChanged: if (due) begin()
    Connections { target: Extras; function onAct(id, what) { if (id === "daily") root.begin() } }
    function begin() { last = today; file.keep({ day: today }); if (Weather.town) Weather.check(true, true); Events.ask(); wait.n = 0; wait.restart() }
    Timer { id: wait; property int n: 0; interval: 1500; repeat: true; onTriggered: if (++n > 20 || n > 1 && Events.ready && (!Weather.town || Weather.now || Weather.problem)) { stop(); root.say() } }      // both take a second or two
    function some(l) { return l.slice(0, 3).join(", ") + (l.length > 3 ? " and " + (l.length - 3) + " more" : "") }
    function say() {
        const d = Weather.days.find(d => d.day === today), ev = Events.failed ? [] : Events.events.filter(e => e.start.slice(0, 10) <= today), to = Todo.rows.filter(t => t.rank < 2), out = [];
        if (d) out.push(Weather.cap(d.sky) + ", " + Weather.deg(d.low) + " to " + Weather.deg(d.high) + (d.rain_chance >= 30 ? ", rain " + Math.round(d.rain_chance) + "%" : ""));
        if (ev.length) out.push(some(ev.map(e => (e.allDay ? "" : e.start.slice(11, 16) + " ") + (e.title || "No title"))));
        if (to.length) out.push("To do: " + some(to.map(t => t.text)));
        Notifs.note({ app: "Today", key: "daily", icon: "today", title: Qt.formatDate(clock.date, "dddd, d MMMM"), text: out.length ? out.join("\n") : "Nothing planned and nothing to do", seconds: 30 });
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
